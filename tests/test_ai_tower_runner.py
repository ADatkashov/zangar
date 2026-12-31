"""AI Tower runner and monitor. The runtime is faked here; a real run is recorded in docs/ai-tower/ACCEPTANCE.md."""
import io
import json
import subprocess
import sys
import tempfile
import threading
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from scripts.ai_tower import claude_code, github_sync, runner  # noqa: E402
from scripts.ai_tower.client import Tower, TowerError  # noqa: E402

ASSIGNMENT = {'runId': 'r1', 'leaseToken': 'lease', 'previousSessionId': None, 'feedback': 'attach the log',
              'agent': {'id': 'ZANGAR-QA', 'role': 'Quality', 'description': 'd', 'tools': ['Read']},
              'task': {'id': 't1', 'seq': 7, 'type': 'TASK', 'title': 'Check', 'description': 'x', 'acceptance': 'y'}}


class FakeTower:
    def __init__(self):
        self.calls = []

    def call(self, method, path, body=None):
        self.calls.append((method, path, body))
        if path.endswith('/claim'):
            return ASSIGNMENT
        if path.endswith('/inbox'):
            return [{'id': 'm1', 'sender': 'ZANGAR-DB', 'type': 'HANDOFF', 'subject': 's', 'body': 'b'}]
        return None

    deliver = call


class FakeWorkspaces:
    changed = ''

    def open(self, task_id):
        return Path('.'), 'abc123'

    def changes(self, path):
        return self.changed


class FakeRuntime:
    def __init__(self, events):
        self.events = events

    def run(self, prompt, cwd, tools, resume, on_received, cancel):
        self.prompt = prompt
        outcome = claude_code.Outcome()
        for event in self.events:
            claude_code.read_event(event, outcome, on_received)
        return outcome


ANSWERED = [{'type': 'system', 'session_id': 's1'},
            {'type': 'assistant', 'session_id': 's1', 'message': {'content': [
                {'type': 'tool_use', 'name': 'Read', 'input': {'file_path': 'README.md'}}]}},
            {'type': 'result', 'subtype': 'success', 'is_error': False, 'result': 'ok', 'total_cost_usd': 0.01}]


class RunnerTest(unittest.TestCase):
    def run_once(self, events, changed=''):
        tower, workspaces, runtime = FakeTower(), FakeWorkspaces(), FakeRuntime(events)
        workspaces.changed = changed
        state = runner.Runner(tower, runtime, workspaces, heartbeat_seconds=60).once()
        finish = next(body for _, path, body in tower.calls if path.endswith('/finish'))
        return state, finish['outcome'], [path for _, path, _ in tower.calls], runtime

    def test_receipt_is_confirmed_before_the_result(self):
        state, outcome, paths, runtime = self.run_once(ANSWERED)
        self.assertEqual(state, 'SUCCEEDED')
        self.assertLess(paths.index('/api/v1/runner/runs/r1/ack'), paths.index('/api/v1/runner/runs/r1/finish'))
        self.assertIn('/api/v1/runner/agents/ZANGAR-QA/inbox/m1/ack', paths)
        self.assertIn('commit:abc123', outcome['evidence'])
        self.assertIn('tool:Read README.md', outcome['evidence'])
        self.assertIn('attach the log', runtime.prompt)

    def test_risk_work_gets_only_the_approved_text(self):
        risky = {**ASSIGNMENT, 'task': {**ASSIGNMENT['task'], 'risk': 'PAID'}}
        prompt = runner.build_prompt(risky, [{'sender': 'ZANGAR-DB', 'type': 'HANDOFF', 'subject': 's', 'body': 'extra'}])
        self.assertNotIn('extra', prompt)
        self.assertNotIn('attach the log', prompt)
        self.assertIn(ASSIGNMENT['task']['title'], prompt)

    def test_no_model_answer_means_no_receipt_and_no_evidence(self):
        state, outcome, paths, _ = self.run_once(
            [{'type': 'result', 'subtype': 'success', 'is_error': True, 'result': 'auth'}])
        self.assertEqual(state, 'FAILED')
        self.assertEqual(outcome['errorCode'], 'runtime_error')
        self.assertEqual(outcome['evidence'], [])
        self.assertNotIn('/api/v1/runner/runs/r1/ack', paths)

    def test_a_read_only_task_that_changed_files_fails(self):
        state, outcome, _, _ = self.run_once(ANSWERED, changed=' M file')
        self.assertEqual((state, outcome['errorCode']), ('FAILED', 'unexpected_changes'))


class AdapterTest(unittest.TestCase):
    def test_server_cannot_grant_shell_or_write_tools(self):
        args = claude_code.command('claude', ['Read', 'Bash', 'Write'], 'id', None, 5, None)
        self.assertEqual(args[args.index('--tools') + 1], 'Read')
        self.assertNotIn('bypassPermissions', args)
        self.assertNotIn('--allowedTools', args, 'it would open every path to reading')
        self.assertEqual(args[args.index('--permission-mode') + 1], 'dontAsk')

    def test_secrets_are_not_inherited(self):
        env = claude_code.child_env({'PATH': '/bin', 'AI_TOWER_RUNNER_TOKEN': 'x', 'GH_TOKEN': 'y', 'ANTHROPIC_API_KEY': 'z',
                                     'CLAUDE_CODE_USE_BEDROCK': '1', 'PGPASSWORD': 'p', 'LC_ALL': 'C'})
        self.assertEqual(env, {'PATH': '/bin', 'LC_ALL': 'C'})

    def test_cancel_kills_the_process(self):
        cancel = threading.Event()
        cancel.set()
        runtime = claude_code.ClaudeCode(popen=lambda args, **kw: subprocess.Popen(['sleep', '30'], **kw))
        outcome = runtime.run('', tempfile.gettempdir(), [], None, lambda s: None, cancel)
        self.assertTrue(outcome.cancelled)
        self.assertFalse(outcome.succeeded)


class FailureTest(unittest.TestCase):
    def test_a_refused_receipt_kills_the_agent_process(self):
        started = []

        def popen(args, **kw):
            event = json.dumps({'type': 'assistant', 'session_id': 's', 'message': {'content': []}})
            started.append(subprocess.Popen(['sh', '-c', f"echo '{event}'; exec sleep 30"], **kw))
            return started[0]

        def refuse(session_id):
            raise TowerError(409, 'lease_lost')

        with self.assertRaises(TowerError):
            claude_code.ClaudeCode(popen=popen).run('', tempfile.gettempdir(), [], None, refuse, threading.Event())
        self.assertIsNotNone(started[0].poll())

    def test_a_server_error_on_heartbeat_does_not_cancel_the_work(self):
        beaten = threading.Event()
        seen = []

        class Flaky(FakeTower):
            def call(self, method, path, body=None):
                if path.endswith('/heartbeat'):
                    beaten.set()
                    raise TowerError(503, 'unavailable')
                return super().call(method, path, body)

        class Waiting(FakeRuntime):
            def run(self, prompt, cwd, tools, resume, on_received, cancel):
                beaten.wait(5)
                seen.append(cancel.wait(0.2))
                return super().run(prompt, cwd, tools, resume, on_received, cancel)

        state = runner.Runner(Flaky(), Waiting(ANSWERED), FakeWorkspaces(), heartbeat_seconds=0.01).once()
        self.assertEqual((state, seen), ('SUCCEEDED', [False]))


class ClientAndMonitorTest(unittest.TestCase):
    def test_token_is_not_sent_in_clear_text_to_another_host(self):
        with self.assertRaises(ValueError):
            Tower('http://example.com', 't')

    def test_refusals_are_not_retried(self):
        calls = []

        def opener(request, timeout):
            calls.append(1)
            raise __import__('urllib.error').error.HTTPError(request.full_url, 409, 'c', {},
                                                              io.BytesIO(json.dumps({'code': 'lease_lost'}).encode()))

        with self.assertRaises(TowerError):
            Tower('http://127.0.0.1:1', 't', opener).deliver('POST', '/x', {}, sleep=lambda s: None)
        self.assertEqual(len(calls), 1)

    def test_attribution_needs_an_explicit_identifier(self):
        self.assertEqual(github_sync.attribute('[ZANGAR-QA] fix'), 'ZANGAR-QA')
        self.assertEqual(github_sync.attribute('ZANGAR-FLUTTER-DS: tokens'), 'ZANGAR-FLUTTER-DS')
        self.assertEqual(github_sync.attribute('Marketing wave 5 for ZANGAR-QA'), 'UNATTRIBUTED')

    def test_main_without_a_gate_is_not_green(self):
        answers = {'repos/o/r/commits/main': {'sha': 'h'}, 'repos/o/r/commits/h/statuses?per_page=100': []}
        self.assertEqual(github_sync.main_ci('o/r', 'now', answers.get)[0]['state'], 'NO_STATUS')


if __name__ == '__main__':
    unittest.main()
