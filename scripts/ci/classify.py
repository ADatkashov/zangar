#!/usr/bin/env python3
"""Classify a failed GitHub Actions job from its failed step, annotations and log.

Every signature below was derived from real logs of this repository (see
docs/ci-cd/FAILURE_CLASSIFICATION.md). The classifier is conservative: a job is retryable only when a
transient signature matches AND nothing in the log points at the code, the configuration or a security
finding. Unknown or mixed means no retry. SECURITY, TEST, BUILD and LINT are never retried.

Logs are untrusted input: they are only matched against these patterns, never executed.
"""
import argparse
import json
import re
import sys
from dataclasses import asdict, dataclass

CLASSES = ("INFRASTRUCTURE", "BUILD", "TEST", "LINT", "SECURITY", "DEPENDENCY", "DATABASE", "NETWORK",
           "RUNNER_CAPACITY", "CONFIGURATION", "DEPLOYMENT", "UNKNOWN")
# Never retried automatically, whatever else the log says.
NEVER_RETRY = frozenset({"SECURITY", "TEST", "BUILD", "LINT", "DATABASE", "CONFIGURATION", "DEPLOYMENT",
                         "UNKNOWN"})
STRATEGY = {
    "INFRASTRUCTURE": "Retry once when a transient signature matched; if it repeats, fix the runner or emulator setup.",
    "BUILD": "Never retry. The author fixes the compile or packaging error.",
    "TEST": "Never retry. The author fixes the test or the code; a suspected flaky test goes to the flaky report.",
    "LINT": "Never retry. The author fixes analyzer, format or architecture-rule findings.",
    "SECURITY": "Never retry. Treat as a finding: rotate or fix, then push a new commit.",
    "DEPENDENCY": "Retry with backoff only for rate limits, 5xx and corrupt downloads. A missing version is fixed in code.",
    "DATABASE": "Never retry. Migrations and database state need a person.",
    "NETWORK": "Retry with backoff; checkout and action downloads already retry inside the job.",
    "RUNNER_CAPACITY": "Retry with a long backoff; nothing ran, so the retry is safe.",
    "CONFIGURATION": "Never retry. Fix the workflow, secret, variable or file permission.",
    "DEPLOYMENT": "Never retry automatically. A person checks the target state first.",
    "UNKNOWN": "Never retry. Read the log; add a signature here if the cause is transient.",
}

AGGREGATE_JOBS = frozenset({"ci-gate", "foundation-gate", "Identity Gate", "Green main gate"})
NOT_ACQUIRED = "was not acquired by Runner of type hosted"
SUPERSEDED = "Canceling since a higher priority waiting request"


@dataclass(frozen=True)
class Signature:
    id: str
    cls: str
    pattern: str
    transient: bool = False
    step: str = ""  # when set, the failed step name must match


TAIL = 60

# Findings about the code, configuration or security. Any one of these blocks a retry. First match wins.
BLOCKING = (
    Signature("gitleaks_finding", "SECURITY", r"leaks found: [1-9]"),
    Signature("flutter_tests_failed", "TEST", r"Some tests failed\.|^\d\d:\d\d \+\d+( ~\d+)? -\d+: .*\[E\]"),
    Signature("gradle_tests_failed", "TEST", r"\d+ tests? completed, [1-9]\d* failed|^\s*\S+Tests? > .+ FAILED|> Task :test FAILED"),
    Signature("python_tests_failed", "TEST", r"^(FAIL|ERROR): test\w* \(|^FAILED \((failures|errors)="),
    Signature("app_crash", "TEST", r"##\[error\](fatal exception in logcat|app process is not running)"),
    Signature("e2e_assertion", "TEST", r"^AssertionError: "),
    Signature("java_compile", "BUILD", r"\.(java|kt):\d+: error:|Compilation failed; see the compiler output|^e: file://"),
    Signature("dart_compile", "BUILD", r"\.dart:\d+:\d+: Error:"),
    Signature("android_aar_metadata", "BUILD", r"issues were found when checking AAR metadata"),
    Signature("android_lint_crash", "BUILD", r"Unexpected failure during lint analysis"),
    Signature("command_judged_functional", "BUILD", r"command failed \(functional failure, not retried\)"),
    Signature("analyzer_findings", "LINT", r"^\d+ issues? found\. \(ran in"),
    Signature("migration_rule", "DATABASE", r"Versioned migration changed or removed|Migration checksum mismatch|"
                                             r"FlywayValidateException|Validate failed: Migrations"),
    Signature("jdk_mismatch", "CONFIGURATION", r"Unsupported class file major version"),
    Signature("not_executable", "CONFIGURATION", r"Permission denied: '\./gradlew'|\./gradlew: Permission denied"),
    Signature("invalid_yaml", "CONFIGURATION", r"^yaml\.(scanner\.ScannerError|parser\.ParserError)"),
    Signature("missing_setting", "CONFIGURATION", r"##\[error\](missing [A-Z][A-Z0-9_]+|.* service not found)|"
                                                  r"reserved test phone already in use"),
    Signature("missing_dependency", "DEPENDENCY", r"> Could not find [\w.-]+:[\w.-]+:[\w.-]+"),
)

# Positively identified transient causes. `step` limits a signature to the step where it can be the cause.
_BUILD_STEPS = r"build|test|docker|Run |bootJar|gradle|identity-stack|BFF"
TRANSIENT = (
    Signature("dependency_rate_limit_or_5xx", "DEPENDENCY",
              r"Received status code (429|5\d\d) from server|toomanyrequests: |"
              r"429 Too Many Requests.*(maven|gradle|pub\.dev|registry)", True, _BUILD_STEPS),
    Signature("dependency_download_network", "NETWORK",
              r"Could not (GET|HEAD|download) .*(Read timed out|Connect timed out|Connection reset|"
              r"Remote host terminated|Premature (end of|EOF)|UnknownHost|name resolution)|"
              r"> Connect to \S+:443 .*failed: |"
              r"failed to (resolve source metadata|do request).*(i/o timeout|TLS handshake timeout|connection reset)",
              True, _BUILD_STEPS),
    Signature("sdk_download_corrupt", "DEPENDENCY",
              r"An error occurred while preparing SDK package [^:]+(\([^)]*\))?[^:]*: "
              r"(Error reading Zip content|Premature EOF)", True),
    Signature("checkout_network", "NETWORK",
              r"##\[error\](fatal: unable to access 'https://github\.com/|error: RPC failed|fatal: early EOF)",
              True, r"checkout|Set up job"),
    Signature("action_download_timeout", "NETWORK", r"##\[error\].*(Failed to resolve action download info|"
                                                     r"Failed to download archive)", True, r"Set up job|^$"),
    Signature("emulator_boot_timeout", "INFRASTRUCTURE", r"##\[error\]Timeout waiting for emulator to boot",
              True, r"emulator|Install, launch|Capture"),
    Signature("emulator_disconnected", "INFRASTRUCTURE",
              r"^(adb: |error: )device '?emulator-\d+'? not found|^error: closed$", True,
              r"emulator|Install, launch"),
    Signature("runner_lost", "INFRASTRUCTURE",
              r"The hosted runner lost communication with the server|The runner has received a shutdown signal", True),
)

# Fallback when the log says nothing recognizable: name the class from the failed step. Never retried.
STEP_HINTS = (
    (r"gitleaks|secret scan|vulnerability scan", "SECURITY"),
    (r"static analysis|complexity|layering|import boundaries|source sizes|analy[sz]e\b", "LINT"),
    (r"flyway|migration|db order|database", "DATABASE"),
    (r"\btests?\b|e2e", "TEST"),
    (r"build", "BUILD"),
    (r"smoke|deploy|publish", "DEPLOYMENT"),
)


@dataclass
class Result:
    cls: str
    signature: str
    retryable: bool
    evidence: str = ""
    mixed: bool = False
    aggregate: bool = False
    superseded: bool = False

    def to_dict(self):
        data = asdict(self)
        data["strategy"] = STRATEGY[self.cls]
        return data


def sanitize(text, limit=200):
    """Make a log line safe to print: no workflow commands, markdown breaks or token-looking strings."""
    text = text.replace("##[", "[").replace("::", ": :").replace("`", "'")
    text = re.sub(r"(gh[pousr]_|github_pat_|eyJ)[\w.-]{10,}", "[redacted]", text)
    text = re.sub(r"(https?://)[^/\s@]+@", r"\1", text)
    return " ".join(text.split())[:limit]


def clean_log(log):
    """Log lines without timestamps, colors, or the echo of each step's own script."""
    lines, echo = [], False
    for raw in log.splitlines():
        line = re.sub(r"\x1b\[[0-9;]*m", "", re.sub(r"^\ufeff?\d{4}-\d\d-\d\dT[\d:.]+Z ", "", raw))
        line = re.sub(r"^#\d+ \d+\.\d+ |^\d+\.\d{3} ", "", line)  # docker build output prefix
        if line.startswith("##[group]Run "):
            echo = True
        elif echo and line.startswith("##[endgroup]"):
            echo = False
        elif not echo:
            lines.append(line)
    return lines


def _first(signatures, lines, step):
    for signature in signatures:
        if signature.step and not re.search(signature.step, step, re.I):
            continue
        pattern = re.compile(signature.pattern)
        for line in lines:
            if pattern.search(line):
                return signature, line
    return None


def failure_context(lines):
    """Where a transient cause may be read from: Gradle's "What went wrong" blocks, else the lines just before
    the first error. Noise that an earlier retry already overcame must not make a later failure retryable."""
    blocks, inside = [], False
    for line in lines:
        if line.startswith("* What went wrong:"):
            inside = True
        elif line.startswith(("* Try:", "* Exception is:")):
            inside = False
        elif inside:
            blocks.append(line)
    if blocks:
        return blocks
    error = next((i for i, line in enumerate(lines) if line.startswith("##[error]")), None)
    return lines if error is None else lines[max(0, error - TAIL):error + 5]


def classify(job_name, failed_step="", log="", annotations=(), conclusion="failure", steps=1):
    if job_name in AGGREGATE_JOBS:
        return Result("UNKNOWN", "aggregate_gate", False, aggregate=True)
    notes = list(annotations)
    if any(SUPERSEDED in note for note in notes):
        return Result("UNKNOWN", "superseded", False, superseded=True)
    if not steps and any(NOT_ACQUIRED in note for note in notes):
        return Result("RUNNER_CAPACITY", "runner_not_acquired", True, "GitHub annotation: " + NOT_ACQUIRED)
    lines = clean_log(log)
    blocking = _first(BLOCKING, lines, failed_step)
    transient = _first(TRANSIENT, failure_context(lines), failed_step)
    if blocking:
        signature, line = blocking
        return Result(signature.cls, signature.id, False, sanitize(line), mixed=bool(transient))
    if conclusion == "cancelled":
        return Result("UNKNOWN", "cancelled", False)
    if any("exceeded the maximum execution time" in text for text in notes + lines):
        return Result("UNKNOWN", "job_timeout", False, "exceeded the maximum execution time")
    if transient:
        signature, line = transient
        return Result(signature.cls, signature.id, signature.cls not in NEVER_RETRY, sanitize(line))
    for pattern, cls in STEP_HINTS:
        if re.search(pattern, failed_step, re.I):
            return Result(cls, "step_name_only", False, sanitize(failed_step))
    return Result("UNKNOWN", "no_signature", False)


def failed_step(job):
    return next((s["name"] for s in job.get("steps") or [] if s.get("conclusion") == "failure"), "")


def classify_job(job, log="", annotations=()):
    return classify(job["name"], failed_step(job), log, annotations, job.get("conclusion"), len(job.get("steps") or []))


def main(argv=None):
    parser = argparse.ArgumentParser(description="Classify a saved job log.")
    parser.add_argument("log", type=argparse.FileType(errors="replace"))
    parser.add_argument("--job", default="job")
    parser.add_argument("--step", default="")
    args = parser.parse_args(argv)
    print(json.dumps(classify(args.job, args.step, args.log.read()).to_dict(), indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
