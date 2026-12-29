"""Flaky detection over run summaries, and the quarantine register.

Quarantine only labels a flaky test with an owner and a deadline. It never changes an outcome, and an entry
for a required component is rejected: a required check cannot be hidden."""
import argparse
import datetime
import json
from pathlib import Path

import yaml

from scripts.quality.collect import load_summary
from scripts.quality.config import COMPONENTS, ROOT, load_components

QUARANTINE = ROOT / 'quality' / 'quarantine.yaml'


def detect(summaries):
    seen = {}
    for summary in summaries:
        for component in summary['components']:
            for test in component['tests']:
                key = (summary['commit'], component['name'], test['id'])
                record = seen.setdefault(key, {'passed': 0, 'failed': 0, 'first_attempt_failed': False})
                if test['outcome'] in record:
                    record[test['outcome']] += 1
                record['first_attempt_failed'] |= bool(test.get('first_attempt_failed'))
            for test_id in component.get('earlier_only_failures', []):
                key = (summary['commit'], component['name'], test_id)
                record = seen.setdefault(key, {'passed': 0, 'failed': 0, 'first_attempt_failed': False})
                record['first_attempt_failed'] = True
    return [{'commit': commit, 'component': component, 'test': test, 'passed_runs': r['passed'],
             'failed_runs': r['failed'], 'first_attempt_failed': r['first_attempt_failed']}
            for (commit, component, test), r in sorted(seen.items())
            if r['first_attempt_failed'] or (r['passed'] and r['failed'])]


def check_quarantine(entries, components, today=None):
    """Returns the list of violations; an empty list means the register is acceptable."""
    today = today or datetime.datetime.now(datetime.timezone.utc).date()
    required = {c['name']: c['required'] for c in components}
    problems = []
    for index, entry in enumerate(entries):
        if not isinstance(entry, dict):
            problems.append(f'entry {index}: must be a mapping')
            continue
        label = f"entry {index} ({entry.get('component')}: {entry.get('test')})"
        for field in ('component', 'test', 'owner', 'reason'):
            if not str(entry.get(field) or '').strip():
                problems.append(f'{label}: {field} is required')
        expires = entry.get('expires')
        if type(expires) is not datetime.date:
            problems.append(f'{label}: expires must be a date (YYYY-MM-DD)')
        elif expires < today:
            problems.append(f'{label}: expired on {expires}')
        if entry.get('component') not in required:
            problems.append(f'{label}: unknown component')
        elif required[entry['component']]:
            problems.append(f'{label}: a required component cannot be quarantined')
    return problems


def load_quarantine(path=QUARANTINE):
    entries = (yaml.safe_load(Path(path).read_text(encoding='utf-8')) or {}).get('quarantine')
    if not isinstance(entries, list):
        raise ValueError(f'{path}: `quarantine` must be a list')
    return entries


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('summaries', nargs='*')
    parser.add_argument('--quarantine', default=QUARANTINE)
    parser.add_argument('--components', default=COMPONENTS)
    parser.add_argument('--out')
    args = parser.parse_args(argv)
    entries = load_quarantine(args.quarantine)
    problems = check_quarantine(entries, load_components(args.components))
    listed = {(e.get('component'), e.get('test')) for e in entries if isinstance(e, dict)}
    flaky = detect([load_summary(p) for p in args.summaries])
    for record in flaky:
        record['quarantined'] = (record['component'], record['test']) in listed
    if args.out:
        Path(args.out).write_text(json.dumps({'flaky': flaky, 'quarantine_problems': problems}, indent=1),
                                  encoding='utf-8')
    for record in flaky:
        print(f"flaky: {record['component']} {record['test']} passed={record['passed_runs']} "
              f"failed={record['failed_runs']} first_attempt_failed={record['first_attempt_failed']}")
    for problem in problems:
        print(f'quarantine: {problem}')
    print(f'{len(flaky)} flaky test(s), {len(problems)} quarantine problem(s)')
    return 1 if problems else 0


if __name__ == '__main__':
    raise SystemExit(main())
