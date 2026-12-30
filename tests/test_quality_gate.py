import datetime
import unittest
from pathlib import Path

import yaml

from scripts.quality import config, flaky, gate, run

COMPONENTS = [{'name': 'a', 'required': True}, {'name': 'b', 'required': True}, {'name': 'tool', 'required': False}]
CONFIG = gate.load_config()
DEFECT = dict(id='D1', severity='P0', application='client', service='beauty', module='m', environment='dev',
              commit='c', steps='s', expected='e', actual='x', test='', owner='o', status='NEW')


def summary(commit='c', **statuses):
    components = []
    for name, status in statuses.items():
        outcome = 'failed' if status == 'failed' else 'passed'
        tests = [{'id': 't', 'outcome': outcome}]
        components.append({'name': name, 'status': status, 'tests': tests,
                           'totals': {'passed': int(outcome == 'passed'), 'failed': int(outcome == 'failed')}})
    return {'commit': commit, 'components': components}


def proofs(*levels, commit='c', status='passed'):
    names = [n for level in CONFIG['levels'] if level['state'] in levels for n in level['evidence']]
    return [{'id': n, 'commit': commit, 'status': status, 'source': 'run/1'} for n in names]


def state(summaries=(), evidence=(), defects=(), **kwargs):
    return gate.evaluate('c', CONFIG, COMPONENTS, list(summaries), list(evidence), list(defects), **kwargs)['state']


ALL = ('DEV_VERIFIED', 'RELEASE_CANDIDATE', 'READY_FOR_PRODUCTION')
GREEN = summary(a='passed', b='passed')


class GateTest(unittest.TestCase):
    def test_ladder(self):
        self.assertEqual('NOT_READY', state())
        self.assertEqual('NOT_READY', state([summary('other', a='passed', b='passed')]))
        self.assertEqual('IN_VALIDATION', state([summary(a='passed')]))
        self.assertEqual('READY_FOR_DEV', state([GREEN]))
        self.assertEqual('DEV_VERIFIED', state([GREEN], proofs('DEV_VERIFIED')))
        self.assertEqual('RELEASE_CANDIDATE', state([GREEN], proofs('DEV_VERIFIED', 'RELEASE_CANDIDATE')))
        self.assertEqual('READY_FOR_PRODUCTION', state([GREEN], proofs(*ALL)))

    def test_higher_evidence_never_skips_a_level_or_another_commit(self):
        self.assertEqual('READY_FOR_DEV', state([GREEN], proofs('RELEASE_CANDIDATE', 'READY_FOR_PRODUCTION')))
        self.assertEqual('READY_FOR_DEV', state([GREEN], proofs(*ALL, commit='other')))
        unsourced = [{**p, 'source': ''} for p in proofs(*ALL)]
        self.assertEqual('READY_FOR_DEV', state([GREEN], unsourced))

    def test_blockers(self):
        blocked = 'RELEASE_BLOCKED'
        self.assertEqual(blocked, state([summary(a='failed', b='passed')], proofs(*ALL)))
        self.assertEqual(blocked, state([summary(a='error', b='passed')]))
        self.assertEqual(blocked, state([GREEN, summary(a='failed')]))
        self.assertEqual(blocked, state([GREEN], proofs('DEV_VERIFIED', status='failed')))
        self.assertEqual(blocked, state([GREEN], defects=[DEFECT]))
        self.assertEqual(blocked, state([GREEN], defects=[{'id': 'broken'}]))
        self.assertEqual(blocked, state([GREEN], quarantine_problems=['expired']))
        self.assertEqual('READY_FOR_DEV', state([GREEN], defects=[{**DEFECT, 'status': 'VERIFIED'}]))

    def test_caps_and_optional_components(self):
        everything = proofs(*ALL)
        self.assertEqual('DEV_VERIFIED', state([GREEN], everything, [{**DEFECT, 'severity': 'P1'}]))
        retried = summary(a='passed', b='passed')
        retried['components'][0]['tests'][0]['first_attempt_failed'] = True
        self.assertEqual('DEV_VERIFIED', state([retried], everything))
        self.assertEqual('READY_FOR_DEV', state([summary(a='passed', b='passed', tool='failed')]))


class FlakyTest(unittest.TestCase):
    def test_differing_outcomes_on_one_commit_only(self):
        same = flaky.detect([summary(a='passed'), summary(a='failed')])
        self.assertEqual([('a', 't', 1, 1)], [(r['component'], r['test'], r['passed_runs'], r['failed_runs'])
                                              for r in same])
        self.assertEqual([], flaky.detect([summary('c1', a='passed'), summary('c2', a='failed')]))

    def test_quarantine_needs_owner_expiry_and_never_hides_required(self):
        today = datetime.date(2030, 1, 10)
        entry = {'component': 'tool', 'test': 't', 'owner': 'o', 'reason': 'r', 'expires': datetime.date(2030, 1, 10)}
        self.assertEqual([], flaky.check_quarantine([entry], COMPONENTS, today))
        for broken in ({'owner': ''}, {'expires': None}, {'expires': datetime.date(2030, 1, 9)},
                       {'component': 'a'}, {'component': 'nope'}):
            with self.subTest(broken=broken):
                self.assertTrue(flaky.check_quarantine([{**entry, **broken}], COMPONENTS, today))


class RepositoryConfigTest(unittest.TestCase):
    def test_committed_registers_are_valid(self):
        components = config.load_components()
        self.assertTrue(all((config.ROOT / c['path']).is_dir() for c in components))
        self.assertEqual([], flaky.check_quarantine(flaky.load_quarantine(), components))
        self.assertEqual([], gate.check_defects(yaml.safe_load(Path(gate.DEFECTS).read_text())['defects']))

    def test_plan_rejects_unlisted_tests(self):
        with self.assertRaises(SystemExit):
            run.plan([])


if __name__ == '__main__':
    unittest.main()
