"""Run a command; retry ONLY when it failed because of a dependency-download / network
infrastructure error. A failing test, compile error or any other failure is never retried
(retrying hides functional errors). Usage: retry_infra.py [--attempts N] -- <command...>"""
import argparse
import re
import subprocess
import sys
import time

INFRA = re.compile(
    r"Could not (?:GET|HEAD|download)\b|Received status code (?:429|5\d\d)|"
    r"status code[: ]+(?:429|5\d\d)|Too Many Requests|Read timed out|Connect timed out|"
    r"Connection reset|Remote host terminated|Premature end of Content-Length|"
    r"Unknown host|UnknownHostException|Temporary failure in name resolution|"
    r"SSLHandshakeException|Tunnel failed|net::ERR_|Failed host lookup|"
    r"Connection (?:refused|timed out) to (?:repo|plugins|services|pub|storage)|"
    r"An error occurred while preparing SDK package|Error reading Zip content|Premature EOF", re.I)
# A real test/compile failure always wins: never retried even if the log also mentions a network error.
FUNCTIONAL = re.compile(
    r"\d+ tests? completed, \d+ failed|\w+Test > .* FAILED|\.java:\d+: error:|"
    r"Compilation failed|Some tests failed", re.I)
# NOTE: "Execution failed for task ':compileJava'" / ':test' is deliberately NOT functional on its own:
# Gradle prints it for dependency-resolution failures too (the original Maven 429 case).


def is_infra_failure(output):
    return bool(INFRA.search(output)) and not FUNCTIONAL.search(output)


def run(cmd, attempts=3, base_delay=15, sleep=time.sleep, runner=None):
    runner = runner or _stream
    for attempt in range(1, attempts + 1):
        code, output = runner(cmd)
        if code == 0:
            return 0
        if attempt == attempts or not is_infra_failure(output):
            kind = "infrastructure failure, attempts exhausted" if attempt == attempts and is_infra_failure(output) \
                else "functional failure, not retried"
            print(f"::error::command failed ({kind}), exit {code}", flush=True)
            return code
        delay = base_delay * 2 ** (attempt - 1)
        print(f"::warning::infrastructure failure on attempt {attempt}/{attempts}; retrying in {delay}s", flush=True)
        sleep(delay)
    return 1


def _stream(cmd):
    proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace")
    lines = []
    for line in proc.stdout:
        sys.stdout.write(line)
        lines.append(line)
    return proc.wait(), "".join(lines)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--attempts", type=int, default=3)
    ap.add_argument("--delay", type=int, default=15)
    ap.add_argument("command", nargs=argparse.REMAINDER)
    a = ap.parse_args()
    cmd = a.command[1:] if a.command[:1] == ["--"] else a.command
    if not cmd:
        ap.error("no command")
    sys.exit(run(cmd, a.attempts, a.delay))
