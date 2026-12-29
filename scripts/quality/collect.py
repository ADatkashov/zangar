"""Build one summary (JSON + static HTML) from staged component results.

Input layout: <results>/<component-slug>--a<run attempt>/ with meta.json and junit/*.xml or machine.jsonl,
optionally jacoco.xml or lcov.info. A configured component without a directory is `missing`, never passed."""
import argparse
import datetime
import json
import re
from pathlib import Path

from scripts.quality import parsers, report
from scripts.quality.config import COMPONENTS, load_components, slug

SCHEMA_VERSION = 1
ATTEMPT = re.compile(r'--a(\d+)\Z')


def _read_tests(directory):
    machine = directory / 'machine.jsonl'
    if machine.is_file():
        return parsers.parse_machine(machine)
    files = sorted((directory / 'junit').glob('*.xml'))
    if not files:
        return [], ['no test result files'], 0.0
    tests, problems = parsers.parse_junit(files)
    return tests, problems, sum(t['duration_seconds'] for t in tests)


def _read_coverage(directory, problems):
    for name, parse in (('jacoco.xml', parsers.parse_jacoco), ('lcov.info', parsers.parse_lcov)):
        if (directory / name).is_file():
            try:
                return parse(directory / name)
            except Exception as error:  # a broken report is a problem, not zero coverage
                problems.append(f'unreadable coverage {name}: {error}')
    return None


def _read_attempt(directory, commit):
    tests, problems, duration = _read_tests(directory)
    try:
        meta = json.loads((directory / 'meta.json').read_text(encoding='utf-8'))
        exit_code = int(meta['exit_code'])
    except (OSError, ValueError, KeyError, TypeError):
        meta, exit_code = {}, None
        problems.append('meta.json with an exit code is missing')
    failed = any(t['outcome'] == parsers.FAILED for t in tests)
    if exit_code not in (None, 0) and not failed:
        problems.append(f'command exited with {exit_code} without a failed test (build or infrastructure error)')
    same_commit = meta.get('commit') in (None, commit)
    if not same_commit:
        problems.append(f"result belongs to another commit ({str(meta.get('commit'))[:12]})")
    if meta.get('coverage_expected') and not any((directory / n).is_file() for n in ('jacoco.xml', 'lcov.info')):
        problems.append('expected coverage report is missing')
    coverage = _read_coverage(directory, problems)
    if not any(t['outcome'] == parsers.PASSED for t in tests) and not failed:
        problems.append('no test was executed')
    status = 'failed' if failed else 'error' if problems else 'passed'
    return {'status': status, 'tests': tests, 'problems': problems, 'coverage': coverage,
            'duration_seconds': round(meta.get('duration_seconds', duration), 1), 'same_commit': same_commit}


def totals_of(tests):
    counts = {name: sum(1 for t in tests if t['outcome'] == name)
              for name in (parsers.PASSED, parsers.FAILED, parsers.SKIPPED)}
    counts['tests'] = len(tests)
    return counts


def _component(entry, directories, commit):
    base = {'name': entry['name'], 'kind': entry['kind'], 'required': entry['required']}
    if not directories:
        return {**base, 'status': 'missing', 'tests': [], 'totals': totals_of([]), 'coverage': None,
                'duration_seconds': 0, 'problems': ['no result was delivered'], 'attempts': []}
    attempts = [(number, _read_attempt(path, commit)) for number, path in sorted(directories.items())]
    final = dict(attempts[-1][1])
    final.pop('same_commit')
    # A result of another commit says nothing about this one.
    earlier_failed = {t['id'] for _, a in attempts[:-1] if a['same_commit'] for t in a['tests']
                      if t['outcome'] == parsers.FAILED or t.get('first_attempt_failed')}
    # A failed subtest or class fixture can leave no record in the attempt that passed.
    gone = sorted(earlier_failed - {t['id'] for t in final['tests']})
    for test in final['tests']:
        if test['id'] in earlier_failed:
            test['first_attempt_failed'] = True
    history = [{'attempt': n, 'status': a['status'], 'problems': a['problems'],
                'failed': [t['id'] for t in a['tests'] if t['outcome'] == parsers.FAILED]} for n, a in attempts]
    return {**base, **final, 'totals': totals_of(final['tests']), 'attempts': history, 'earlier_only_failures': gone}


def _directories(results, name):
    found = {}
    for path in Path(results).glob(f'{slug(name)}--a*'):
        match = ATTEMPT.search(path.name)
        if match and path.name == slug(name) + match.group(0) and path.is_dir():
            found[int(match.group(1))] = path
    return found


def build_summary(components, results, commit, generated_at=None):
    built = [_component(e, _directories(results, e['name']), commit) for e in components]
    totals = {key: sum(c['totals'][key] for c in built) for key in ('tests', 'passed', 'failed', 'skipped')}
    totals['duration_seconds'] = round(sum(c['duration_seconds'] for c in built), 1)
    totals['components'] = len(built)
    totals['components_not_passed'] = sum(1 for c in built if c['status'] != 'passed')
    now = generated_at or datetime.datetime.now(datetime.timezone.utc).isoformat(timespec='seconds')
    return {'schema_version': SCHEMA_VERSION, 'commit': commit, 'generated_at': now,
            'totals': totals, 'components': built}


def load_summary(path):
    summary = json.loads(Path(path).read_text(encoding='utf-8'))
    if summary.get('schema_version') != SCHEMA_VERSION or not summary.get('commit'):
        raise ValueError(f'{path}: not a schema {SCHEMA_VERSION} quality summary')
    return summary


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--results', required=True)
    parser.add_argument('--commit', required=True)
    parser.add_argument('--components', default=COMPONENTS)
    parser.add_argument('--only', action='append', help='limit to these components (local runs)')
    parser.add_argument('--json', required=True)
    parser.add_argument('--html')
    parser.add_argument('--markdown', help='append a short summary (GitHub job summary)')
    parser.add_argument('--strict', action='store_true', help='fail unless every component passed')
    args = parser.parse_args(argv)
    components = load_components(args.components)
    if args.only:
        unknown = set(args.only) - {c['name'] for c in components}
        if unknown:
            parser.error(f'unknown components: {sorted(unknown)}')
        components = [c for c in components if c['name'] in args.only]
    summary = build_summary(components, args.results, args.commit)
    Path(args.json).write_text(json.dumps(summary, ensure_ascii=False, indent=1), encoding='utf-8')
    if args.html:
        Path(args.html).write_text(report.render_html(summary), encoding='utf-8')
    if args.markdown:
        with open(args.markdown, 'a', encoding='utf-8') as out:
            out.write(report.render_markdown(summary))
    print(report.render_markdown(summary))
    return 1 if args.strict and summary['totals']['components_not_passed'] else 0


if __name__ == '__main__':
    raise SystemExit(main())
