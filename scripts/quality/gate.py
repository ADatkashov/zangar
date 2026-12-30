"""Release gate: the highest state that the evidence for one commit supports. Fail closed."""
import argparse
import json
from pathlib import Path

import yaml

from scripts.quality import flaky
from scripts.quality.collect import load_summary
from scripts.quality.config import COMPONENTS, ROOT, load_components

GATES = ROOT / 'quality' / 'release-gates.yaml'
DEFECTS = ROOT / 'quality' / 'defects.yaml'
ORDER = ['NOT_READY', 'IN_VALIDATION', 'READY_FOR_DEV', 'DEV_VERIFIED', 'RELEASE_CANDIDATE', 'READY_FOR_PRODUCTION']
BLOCKED = 'RELEASE_BLOCKED'
DEFECT_FIELDS = ('id', 'severity', 'application', 'service', 'module', 'environment', 'commit', 'steps',
                 'expected', 'actual', 'test', 'owner', 'status')
SEVERITIES = ('P0', 'P1', 'P2', 'P3')
STATUSES = ('NEW', 'TRIAGED', 'IN_PROGRESS', 'FIXED', 'RETEST_REQUIRED', 'VERIFIED', 'REOPENED', 'BLOCKED')
CLOSED_STATUSES = ('VERIFIED',)


def check_defects(defects):
    if not isinstance(defects, list):
        return ['defect register: `defects` must be a list']
    problems, ids = [], set()
    for index, defect in enumerate(defects):
        if not isinstance(defect, dict):
            problems.append(f'defect {index}: must be a mapping')
            continue
        label = f"defect {defect.get('id', index)}"
        missing = [f for f in DEFECT_FIELDS if f not in defect]
        missing += [f for f in ('id', 'expected', 'actual') if f in defect and not defect[f]]
        if missing:
            problems.append(f'{label}: missing {", ".join(missing)}')
        if defect.get('severity') not in SEVERITIES or defect.get('status') not in STATUSES:
            problems.append(f'{label}: unknown severity or status')
        elif defect['status'] != 'NEW' and not defect.get('owner'):
            problems.append(f'{label}: owner is required after NEW')
        if str(defect.get('id')) in ids:
            problems.append(f'{label}: duplicate id')
        ids.add(str(defect.get('id')))
    return problems


def _component_states(components, summaries):
    """Worst result of each configured component across the summaries of the commit."""
    states = {}
    for entry in components:
        found = [c for s in summaries for c in s['components'] if c['name'] == entry['name']]
        statuses = set()
        for component in found:
            status = component['status']
            totals = component['totals']
            if status == 'passed' and (totals['failed'] or not totals['passed']):
                status = 'error'  # a hand-edited or empty "passed" is not evidence
            statuses.add(status)
        states[entry['name']] = next((s for s in ('failed', 'error', 'passed') if s in statuses), 'missing')
    return states


def _evidence_states(records, commit):
    states = {}
    for record in records:
        if record.get('commit') != commit or not record.get('source'):
            continue
        status = record.get('status')
        if status == 'failed' or (status == 'passed' and states.get(record.get('id')) != 'failed'):
            states[record.get('id')] = status
    return states


def evaluate(commit, config, components, summaries, evidence, defects, quarantine_problems=()):
    summaries = [s for s in summaries if s['commit'] == commit]
    states = _component_states(components, summaries)
    proofs = _evidence_states(evidence, commit)
    blockers = check_defects(defects) + [f'quarantine: {p}' for p in quarantine_problems]
    warnings, open_defects = [], []
    if isinstance(defects, list):
        open_defects = [d for d in defects if isinstance(d, dict) and d.get('status') not in CLOSED_STATUSES]
    blockers += [f"open {d.get('severity')} defect {d.get('id')}" for d in open_defects
                 if d.get('severity') in config['blocking_severities']]
    for entry in components:
        state = states[entry['name']]
        if state in ('failed', 'error'):
            (blockers if entry['required'] else warnings).append(f"component {entry['name']}: {state}")
    blockers += [f'evidence {name}: failed' for name, status in sorted(proofs.items()) if status == 'failed']
    missing = [n for n in (e['name'] for e in components if e['required']) if states[n] == 'missing']
    result = {'commit': commit, 'blockers': blockers, 'warnings': warnings, 'missing': [],
              'open_defects': len(open_defects)}
    if blockers:
        return {**result, 'state': BLOCKED, 'missing': [f'component {n}' for n in missing]}
    required = [e['name'] for e in components if e['required']]
    if not required or len(missing) == len(required):
        return {**result, 'state': 'NOT_READY', 'missing': [f'component {n}' for n in missing]}
    if missing:
        return {**result, 'state': 'IN_VALIDATION', 'missing': [f'component {n}' for n in missing]}
    return _climb(result, config, proofs, open_defects, flaky.detect(summaries))


def _climb(result, config, proofs, open_defects, unstable):
    state = 'IN_VALIDATION'
    for level in config['levels']:
        lacking = [name for name in level['evidence'] if proofs.get(name) != 'passed']
        if lacking:
            result['missing'] = [f"evidence {name} (for {level['state']})" for name in lacking]
            break
        state = level['state']
    caps = [(cap, f"open {d['severity']} defect {d['id']}") for d in open_defects
            for severity, cap in config.get('defect_caps', {}).items() if d['severity'] == severity]
    if unstable and config.get('flaky_cap'):
        caps.append((config['flaky_cap'], f'{len(unstable)} flaky or first-attempt failure(s)'))
    for cap, reason in caps:
        if ORDER.index(cap) < ORDER.index(state):
            state = cap
            result['warnings'].append(f'capped at {cap}: {reason}')
    return {**result, 'state': state}


def load_config(path=GATES):
    config = yaml.safe_load(Path(path).read_text(encoding='utf-8'))
    named = [level['state'] for level in config['levels']]
    caps = list(config.get('defect_caps', {}).values()) + [config.get('flaky_cap') or 'NOT_READY']
    if named != ORDER[2:] or any(c not in ORDER for c in caps) or 'P0' not in config['blocking_severities']:
        raise ValueError(f'{path}: levels must be {ORDER[2:]}, caps known states, and P0 blocking')
    if any(not level['evidence'] for level in config['levels'][1:]):
        raise ValueError(f'{path}: every level above READY_FOR_DEV needs evidence')
    return config


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('summaries', nargs='*')
    parser.add_argument('--commit', required=True)
    parser.add_argument('--evidence', help='directory of *.json evidence records')
    parser.add_argument('--config', default=GATES)
    parser.add_argument('--components', default=COMPONENTS)
    parser.add_argument('--defects', default=DEFECTS)
    parser.add_argument('--quarantine', default=flaky.QUARANTINE)
    parser.add_argument('--json')
    parser.add_argument('--require', choices=ORDER, help='fail unless the state is at least this')
    args = parser.parse_args(argv)
    components = load_components(args.components)
    records = [json.loads(p.read_text(encoding='utf-8')) for p in sorted(Path(args.evidence).glob('*.json'))] \
        if args.evidence else []
    register = yaml.safe_load(Path(args.defects).read_text(encoding='utf-8')) or {}
    result = evaluate(args.commit, load_config(args.config), components,
                      [load_summary(p) for p in args.summaries], records, register.get('defects'),
                      flaky.check_quarantine(flaky.load_quarantine(args.quarantine), components))
    text = json.dumps(result, ensure_ascii=False, indent=1)
    print(text)
    if args.json:
        Path(args.json).write_text(text, encoding='utf-8')
    if args.require:
        return 0 if result['state'] != BLOCKED and ORDER.index(result['state']) >= ORDER.index(args.require) else 1
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
