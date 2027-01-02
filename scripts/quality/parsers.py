"""Parsers of real tool output: JUnit XML, `flutter test --machine` / `dart test --reporter json`,
JaCoCo XML and LCOV. A parser never guesses: anything unreadable or incomplete is reported as a problem."""
import json
import xml.etree.ElementTree as ET
from pathlib import Path

PASSED, FAILED, SKIPPED = 'passed', 'failed', 'skipped'
_RANK = {SKIPPED: 0, PASSED: 1, FAILED: 2}


def _test(test_id, outcome, duration=0.0, message='', first_attempt_failed=False):
    record = {'id': test_id, 'outcome': outcome, 'duration_seconds': round(duration, 3)}
    if message:
        record['message'] = message[:2000]
    if first_attempt_failed:
        record['first_attempt_failed'] = True
    return record


def merge_tests(records):
    """Same id more than once in one run: the worst outcome wins and a mix of outcomes stays flagged."""
    merged = {}
    for record in records:
        known = merged.get(record['id'])
        if known is None:
            merged[record['id']] = dict(record)
            continue
        mixed = {known['outcome'], record['outcome']} >= {PASSED, FAILED}
        flagged = mixed or known.get('first_attempt_failed') or record.get('first_attempt_failed')
        if _RANK[record['outcome']] > _RANK[known['outcome']]:
            merged[record['id']] = dict(record)
        if flagged:
            merged[record['id']]['first_attempt_failed'] = True
    return [merged[key] for key in sorted(merged)]


def _junit_case(case):
    test_id = f"{case.get('classname', '')}::{case.get('name', '')}"
    duration = float(case.get('time') or 0)
    bad = case.find('failure')
    if bad is None:
        bad = case.find('error')
    if bad is not None:
        return _test(test_id, FAILED, duration, bad.get('message') or (bad.text or ''))
    if case.find('skipped') is not None:
        return _test(test_id, SKIPPED, duration)
    rerun = case.find('flakyFailure') is not None or case.find('flakyError') is not None
    return _test(test_id, PASSED, duration, first_attempt_failed=rerun)


def _junit_suite(suite, name, tests, problems):
    cases = suite.findall('testcase')
    for case in cases:
        try:
            float(case.get('time') or 0)
        except ValueError as error:
            problems.append(f'unreadable number in JUnit file {name}: {error}')
            del case.attrib['time']  # the outcome is still evidence
        tests.append(_junit_case(case))
    broken = int(suite.get('failures') or 0) + int(suite.get('errors') or 0)
    seen = sum(1 for c in cases if c.find('failure') is not None or c.find('error') is not None)
    if broken > seen or int(suite.get('tests') or 0) > len(cases):
        problems.append(f'{name}: suite counters exceed the listed test cases')


def parse_junit(paths):
    tests, problems = [], []
    for path in sorted(map(Path, paths)):
        try:
            root = ET.parse(path).getroot()
        except (ET.ParseError, OSError) as error:
            problems.append(f'unreadable JUnit file {path.name}: {error}')
            continue
        suites = [root] if root.tag == 'testsuite' else root.findall('.//testsuite')
        if not suites:
            problems.append(f'{path.name}: no testsuite element')
        for suite in suites:
            try:
                _junit_suite(suite, path.name, tests, problems)
            except ValueError as error:
                problems.append(f'unreadable number in JUnit file {path.name}: {error}')
    return merge_tests(tests), problems


def _relative_suite(path):
    path = path.replace('\\', '/')
    at = path.rfind('/test/')
    return path[at + 1:] if at >= 0 else path


class _MachineStream:
    def __init__(self):
        self.suites, self.started, self.errors = {}, {}, {}
        self.tests, self.done, self.duration = [], None, 0.0

    def feed(self, event):
        kind = event.get('type')
        self.duration = max(self.duration, event.get('time', 0) / 1000)
        if kind == 'suite':
            self.suites[event['suite']['id']] = _relative_suite(event['suite'].get('path') or '')
        elif kind == 'testStart':
            self.started[event['test']['id']] = (event['test'], event.get('time', 0))
        elif kind == 'error':
            self.errors.setdefault(event['testID'], str(event.get('error', '')))
        elif kind == 'testDone':
            self._finish(event)
        elif kind == 'done':
            self.done = event

    def _id(self, test):
        return f"{self.suites.get(test.get('suiteID'), '?')}::{test.get('name', '')}"

    def _finish(self, event):
        test, begun = self.started.pop(event['testID'], (None, 0))
        if test is None:
            return
        ok = event.get('result') == 'success'
        if event.get('hidden') and ok:
            return
        outcome = SKIPPED if event.get('skipped') else PASSED if ok else FAILED
        message = self.errors.get(event['testID'], '')
        self.tests.append(_test(self._id(test), outcome, (event.get('time', 0) - begun) / 1000,
                                message, first_attempt_failed=ok and bool(message)))


def parse_machine(path):
    stream, problems = _MachineStream(), []
    for line in Path(path).read_text(encoding='utf-8', errors='replace').splitlines():
        if not line.startswith('{'):
            continue  # tool chatter and the bracketed daemon messages of `flutter --machine`
        try:
            stream.feed(json.loads(line))
        except (ValueError, KeyError, TypeError) as error:
            problems.append(f'unreadable test event: {type(error).__name__}')
    for test, _ in stream.started.values():
        stream.tests.append(_test(stream._id(test), FAILED, message='did not finish'))
    if stream.done is None:
        problems.append('test stream has no final "done" event (truncated run)')
    elif stream.done.get('success') is not True and not any(t['outcome'] == FAILED for t in stream.tests):
        problems.append('test runner reported failure without a failed test')
    return merge_tests(stream.tests), problems, stream.duration


def coverage_record(source, covered, total):
    return {'source': source, 'lines_covered': covered, 'lines_total': total,
            'percent': round(100 * covered / total, 2) if total else None}


def parse_jacoco(path):
    root = ET.parse(path).getroot()
    for counter in root.findall('counter'):
        if counter.get('type') == 'LINE':
            covered = int(counter.get('covered'))
            return coverage_record('jacoco', covered, covered + int(counter.get('missed')))
    raise ValueError('JaCoCo report has no LINE counter')


def parse_lcov(path):
    lines, summary, source = {}, {}, None
    for line in Path(path).read_text(encoding='utf-8').splitlines():
        key, _, value = line.partition(':')
        if key == 'SF':
            source = value
            lines.setdefault(source, {})
        elif key == 'DA' and source:
            number, hits = value.split(',')[:2]
            lines[source][number] = max(int(hits), lines[source].get(number, 0))
        elif key in ('LF', 'LH') and source:
            summary.setdefault(source, {})[key] = int(value)
    if not lines:
        raise ValueError('LCOV report has no source files')
    total = covered = 0
    for name, hits in lines.items():
        total += len(hits) if hits else summary.get(name, {}).get('LF', 0)
        covered += sum(1 for h in hits.values() if h > 0) if hits else summary.get(name, {}).get('LH', 0)
    return coverage_record('lcov', covered, total)
