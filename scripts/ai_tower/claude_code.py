"""Claude Code runtime adapter: `claude -p` with stream-json output (verified with CLI 2.1.358).

Supported: start, instructions, receipt confirmation (first model message), live cancel, result, tool log, resume of the
same runner's session, usage estimate. Not supported: pausing a running turn, or attaching to an existing cloud chat.
"""
import json
import os
import shutil
import signal
import subprocess
import threading
import uuid

# Hard cap of this runner whatever the server asks for: no shell, no writes, no network.
ALLOWED_TOOLS = ('Read', 'Grep', 'Glob')
# Only these reach the agent process: what the CLI needs to start, reach the network and use the existing login. Anything
# else (tokens, cloud credentials, variables that switch to a metered provider) stays with the runner.
PASSED_ENV = ('PATH', 'HOME', 'USER', 'LOGNAME', 'SHELL', 'LANG', 'TERM', 'TMPDIR', 'XDG_CONFIG_HOME', 'CLAUDE_CONFIG_DIR',
              'CLAUDE_CODE_OAUTH_TOKEN', 'HTTP_PROXY', 'HTTPS_PROXY', 'NO_PROXY', 'http_proxy', 'https_proxy', 'no_proxy',
              'SSL_CERT_FILE', 'SSL_CERT_DIR', 'NODE_EXTRA_CA_CERTS')


def child_env(environ):
    return {k: v for k, v in environ.items() if k in PASSED_ENV or k.startswith('LC_')}


def detect(binary='claude', run=subprocess.run):
    if not shutil.which(binary):
        return None
    out = run([binary, '--version'], capture_output=True, text=True, timeout=30)
    return out.stdout.strip() if out.returncode == 0 else None


def command(binary, tools, session_id, resume, max_turns, model):
    granted = [t for t in tools if t in ALLOWED_TOOLS]
    args = [binary, '-p', '--output-format', 'stream-json', '--verbose', '--tools', ','.join(granted),
            # No --allowedTools: it would pre-approve reading any path, not only the worktree.
            '--permission-mode', 'dontAsk', '--strict-mcp-config',
            '--setting-sources', '', '--max-turns', str(max_turns)]
    args += ['--resume', resume] if resume else ['--session-id', session_id]
    if model:
        args += ['--model', model]
    return args


class Outcome:
    def __init__(self):
        self.session_id = None
        self.succeeded = False
        self.cancelled = False
        self.summary = ''
        self.error_code = None
        self.cost_usd = None
        self.reads = []


def read_event(event, outcome, on_received):
    """Applies one stream-json event. `on_received(session_id)` fires once, when the model has answered."""
    kind = event.get('type')
    if event.get('session_id'):
        outcome.session_id = event['session_id']
    if kind == 'assistant':
        on_received(outcome.session_id)
        for block in event.get('message', {}).get('content', []):
            if block.get('type') == 'tool_use':
                target = block.get('input', {})
                outcome.reads.append(f"{block.get('name')} {target.get('file_path') or target.get('pattern') or ''}".strip())
    elif kind == 'result':
        # An API or auth failure may still carry subtype "success": is_error decides.
        outcome.succeeded = event.get('subtype') == 'success' and not event.get('is_error')
        outcome.summary = str(event.get('result') or '')
        outcome.cost_usd = event.get('total_cost_usd')
        if not outcome.succeeded:
            outcome.error_code = event.get('subtype') if event.get('subtype') != 'success' else 'runtime_error'


class ClaudeCode:
    name = 'CLAUDE_CODE'

    def __init__(self, binary='claude', max_turns=20, timeout=900, model=None, popen=subprocess.Popen):
        self.binary, self.max_turns, self.timeout, self.model, self.popen = binary, max_turns, timeout, model, popen

    def run(self, prompt, cwd, tools, resume, on_received, cancel):
        """`cancel` is a threading.Event; setting it kills the whole process group."""
        outcome = Outcome()
        process = self.popen(command(self.binary, tools, str(uuid.uuid4()), resume, self.max_turns, self.model), cwd=cwd,
                             stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True,
                             env=child_env(os.environ), start_new_session=True)
        done = threading.Event()
        timed_out = threading.Event()

        def kill():
            try:
                os.killpg(process.pid, signal.SIGKILL)
            except ProcessLookupError:
                pass

        def watch():
            waited = 0.0
            while not done.wait(0.5):
                waited += 0.5
                if waited >= self.timeout:
                    timed_out.set()
                if cancel.is_set() or timed_out.is_set():
                    kill()
                    return

        watcher = threading.Thread(target=watch, daemon=True)
        watcher.start()
        try:
            process.stdin.write(prompt)
            process.stdin.close()
            for line in process.stdout:
                try:
                    event = json.loads(line)
                except ValueError:
                    continue
                read_event(event, outcome, on_received)
            code = process.wait()
        finally:
            done.set()
            if process.poll() is None:  # an error above: never leave an unsupervised agent running
                kill()
                process.wait()
            process.stdout.close()
        if timed_out.is_set():
            outcome.succeeded, outcome.error_code = False, 'timeout'
        elif cancel.is_set():
            outcome.succeeded, outcome.cancelled, outcome.error_code = False, True, 'cancelled'
        elif not outcome.succeeded and not outcome.error_code:
            outcome.error_code = f'exit_{code}'
        return outcome
