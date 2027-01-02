import json
import tempfile
import unittest
from pathlib import Path

from scripts.quality import collect, flaky, parsers, report, unittest_junit

COMPONENTS = [{'name': 'backend:x', 'kind': 'gradle', 'required': True},
              {'name': 'app:y', 'kind': 'flutter', 'required': True}]
JUNIT = '''<testsuite name="s" tests="3" failures="1" errors="0" skipped="1">
<testcase classname="A" name="ok" time="0.5"/>
<testcase classname="A" name="bad" time="0.1"><failure message="&lt;script&gt;x()&lt;/script&gt;">t</failure></testcase>
<testcase classname="A" name="off"><skipped/></testcase></testsuite>'''


def machine(*results, done=True, success=True):
    events = [{'type': 'suite', 'suite': {'id': 0, 'path': '/ci/apps/y/test/a_test.dart'}}]
    for number, (name, result, extra) in enumerate(results, 1):
        events.append({'type': 'testStart', 'test': {'id': number, 'name': name, 'suiteID': 0}, 'time': 10})
        if extra.get('error'):
            events.append({'type': 'error', 'testID': number, 'error': extra['error']})
        if result:
            events.append({'type': 'testDone', 'testID': number, 'result': result, 'time': 30,
                           'hidden': extra.get('hidden', False), 'skipped': extra.get('skipped', False)})
    if done:
        events.append({'type': 'done', 'success': success, 'time': 40})
    return '[{"event":"test.startedProcess"}]\n' + ''.join(json.dumps(e) + '\n' for e in events)


class Staged(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)

    def stage(self, slug, files, exit_code=0, attempt=1, **meta):
        directory = self.root / f'{slug}--a{attempt}'
        for name, text in {**files, 'meta.json': json.dumps({'exit_code': exit_code, 'commit': 'abc', **meta})}.items():
            (directory / name).parent.mkdir(parents=True, exist_ok=True)
            (directory / name).write_text(text)

    def summary(self):
        return collect.build_summary(COMPONENTS, self.root, 'abc', 'now')


class ParserTest(Staged):
    def test_bad_number_is_a_problem_not_a_crash(self):
        self.stage('backend-x', {'junit/a.xml': JUNIT.replace('time="0.5"', 'time="invalid"')})
        backend = self.summary()['components'][0]
        self.assertEqual('failed', backend['status'])  # the other cases' outcomes survive
        self.assertEqual(3, len(backend['tests']))
        self.assertTrue(any('unreadable number' in p for p in backend['problems']))

    def test_earlier_attempts_count_only_for_this_commit_and_are_never_forgotten(self):
        passed = JUNIT.replace('failures="1"', 'failures="0"').replace('tests="3"', 'tests="1"')
        passed = passed[:passed.index('<testcase classname="A" name="bad"')] + '</testsuite>'
        self.stage('backend-x', {'junit/a.xml': JUNIT}, exit_code=1, commit='abc')
        self.stage('backend-x', {'junit/a.xml': passed}, attempt=2, commit='abc')
        self.assertEqual(['A::bad'], self.summary()['components'][0]['earlier_only_failures'])
        flaky_tests = [r['test'] for r in flaky.detect([self.summary()])]
        self.assertEqual(['A::bad'], flaky_tests)
        for meta in ({'commit': 'other'}, {'commit': None}):
            self.stage('backend-x', {'junit/a.xml': JUNIT}, exit_code=1, **meta)
            self.assertEqual([], self.summary()['components'][0]['earlier_only_failures'], meta)

    def test_junit_outcomes_and_escaped_html(self):
        self.stage('backend-x', {'junit/a.xml': JUNIT}, exit_code=1)
        summary = self.summary()
        backend = summary['components'][0]
        self.assertEqual({'tests': 3, 'passed': 1, 'failed': 1, 'skipped': 1}, backend['totals'])
        self.assertEqual('failed', backend['status'])
        page = report.render_html(summary)
        self.assertNotIn('<script>', page)
        self.assertIn('&lt;script&gt;', page)
        self.assertIn('prefers-color-scheme', page)
        self.assertNotIn('http://', page)
        self.assertNotIn('https://', page)

    def test_missing_component_is_not_passed_and_strict_fails(self):
        summary = self.summary()
        self.assertEqual(['missing', 'missing'], [c['status'] for c in summary['components']])
        config = self.root / 'c.yaml'
        config.write_text(json.dumps({'components': COMPONENTS}))
        code = collect.main(['--results', str(self.root), '--commit', 'abc', '--components', str(config),
                             '--json', str(self.root / 's.json'), '--strict'])
        self.assertEqual(1, code)

    def test_fail_closed_on_incomplete_evidence(self):
        passing = {'machine.jsonl': machine(('t', 'success', {}))}
        cases = {
            'no meta exit code': (passing, None, {}),
            'crash after green tests': (passing, 1, {}),
            'other commit': (passing, 0, {'commit': 'zzz'}),
            'coverage missing': (passing, 0, {'coverage_expected': True}),
            'truncated': ({'machine.jsonl': machine(('t', 'success', {}), done=False)}, 0, {}),
            'all skipped': ({'machine.jsonl': machine(('t', 'success', {'skipped': True}))}, 0, {}),
            'no files': ({}, 0, {}),
        }
        for name, (files, code, meta) in cases.items():
            with self.subTest(name):
                self.stage('app-y', files, exit_code=code, **meta)
                self.assertEqual('error', self.summary()['components'][1]['status'])
                for leftover in (self.root / 'app-y--a1').rglob('*'):
                    if leftover.is_file():
                        leftover.unlink()

    def test_machine_stream(self):
        path = self.root / 'm.jsonl'
        path.write_text(machine(('loading', 'success', {'hidden': True}), ('ok', 'success', {}),
                                ('retried', 'success', {'error': 'once'}), ('hang', None, {}), success=False))
        tests, problems, _ = parsers.parse_machine(path)
        by_name = {t['id'].split('::')[1]: t for t in tests}
        self.assertEqual({'ok', 'retried', 'hang'}, set(by_name))
        self.assertTrue(tests[0]['id'].startswith('test/a_test.dart::'))
        self.assertTrue(by_name['retried']['first_attempt_failed'])
        self.assertEqual('failed', by_name['hang']['outcome'])
        self.assertEqual([], problems)

    def test_earlier_attempt_failure_stays_visible(self):
        self.stage('app-y', {'machine.jsonl': machine(('t', 'failure', {}), success=False)}, exit_code=1)
        self.stage('app-y', {'machine.jsonl': machine(('t', 'success', {}))}, attempt=2)
        component = self.summary()['components'][1]
        self.assertEqual('passed', component['status'])
        self.assertTrue(component['tests'][0]['first_attempt_failed'])
        self.assertEqual(['failed', 'passed'], [a['status'] for a in component['attempts']])

    def test_duplicate_test_id_keeps_the_failure(self):
        merged = parsers.merge_tests([{'id': 'a', 'outcome': 'failed'}, {'id': 'a', 'outcome': 'passed'}])
        self.assertEqual([{'id': 'a', 'outcome': 'failed', 'first_attempt_failed': True}], merged)

    def test_coverage_reports(self):
        jacoco = self.root / 'j.xml'
        jacoco.write_text('<report name="x"><counter type="LINE" missed="1" covered="3"/></report>')
        self.assertEqual(75.0, parsers.parse_jacoco(jacoco)['percent'])
        lcov = self.root / 'l.info'
        lcov.write_text('SF:a.dart\nDA:1,0\nDA:2,4\nLF:2\nLH:1\nend_of_record\nSF:a.dart\nDA:1,1\nend_of_record\n')
        self.assertEqual((2, 2), (parsers.parse_lcov(lcov)['lines_covered'], parsers.parse_lcov(lcov)['lines_total']))
        lcov.write_text('')
        with self.assertRaises(ValueError):
            parsers.parse_lcov(lcov)

    def test_unittest_results_become_junit(self):
        class Sample(unittest.TestCase):
            def test_ok(self):
                pass

            def test_sub(self):
                with self.subTest(n=1):
                    self.fail('boom\x00')

            @unittest.skip('later')
            def test_skip(self):
                pass

        stream = unittest.TextTestRunner(resultclass=unittest_junit.Result, stream=open(self.root / 'log', 'w'))
        result = stream.run(unittest.defaultTestLoader.loadTestsFromTestCase(Sample))
        stream.stream.stream.close()
        unittest_junit.write_junit(result.records, self.root / 'u.xml')
        tests, problems = parsers.parse_junit([self.root / 'u.xml'])
        self.assertEqual([], problems)
        self.assertEqual(['failed', 'passed', 'skipped'], sorted(t['outcome'] for t in tests))


if __name__ == '__main__':
    unittest.main()
