# Failure classification

Code: `scripts/ci/classify.py`. Signatures were derived from failed job logs of this repository
(2026-12-08 to 2026-12-29). Order of judgement, per failed job:

1. Aggregate gates (`ci-gate`, `foundation-gate`, `Identity Gate`, `Green main gate`) are not failures of their own.
2. Superseded by a newer run (concurrency): not a failure.
3. A finding about code, configuration or security in the log: its class, never retried, even if network
   noise is also present (reported as `mixed`).
4. GitHub annotation "not acquired by Runner" and no step ran: RUNNER_CAPACITY.
5. A positively identified transient signature, limited to the step where it can be the cause.
6. Otherwise the class is named from the failed step for reporting only, or UNKNOWN. Never retried.

The echo of each step's own script (`##[group]Run`) is ignored, so error messages written in a script do not match.

| Class | Signatures (examples) | Retried | Handling |
|---|---|---|---|
| INFRASTRUCTURE | emulator disconnected (`error: closed`, `device 'emulator-5554' not found`), boot timeout, runner lost | yes, once | fix emulator or runner setup if it repeats |
| RUNNER_CAPACITY | macOS or Linux runner not acquired | yes | long backoff; nothing ran |
| DEPENDENCY | Maven/Gradle/registry 429 or 5xx, corrupt Android SDK download | yes | missing version (`Could not find`) is not retried |
| NETWORK | checkout `unable to access` / `early EOF`, action download, download time-outs | yes | |
| TEST | Flutter, Gradle, unittest failures, app crash in logcat, E2E assertion | never | author fixes; flaky report |
| BUILD | javac/Dart errors, AAR metadata, Android lint crash | never | author fixes |
| LINT | analyzer findings, architecture ratchets | never | author fixes |
| SECURITY | gitleaks, vulnerability scan | never | treat as a finding |
| DATABASE | changed Flyway migration, validation | never | person decides |
| CONFIGURATION | missing secret or variable, wrapper not executable, JDK mismatch, broken YAML | never | fix configuration |
| DEPLOYMENT | failed smoke or deploy step | never | check target state first |
| UNKNOWN | nothing recognized, cancelled, job time-out | never | add a signature only with a real log |

Boot-time `adb: device offline` lines are normal and match nothing.

## Measured distribution

1636 of 1700 failed or never-started jobs in the sample were judged; counts are weighted to the group.
CANCELLED 472, AGGREGATE_GATE 310, UNKNOWN 231, DEPENDENCY 178 (154 transient downloads), RUNNER_CAPACITY 156,
TEST 132, INFRASTRUCTURE 77, LINT 56, BUILD 30, NETWORK 21, SECURITY 21, CONFIGURATION 7, DATABASE 6, DEPLOYMENT 3.
Infrastructure, network and capacity are 27.7% of judged real failures (dependency downloads not included).

Known gap: most of UNKNOWN is `DEV app login capture`, where an emulator problem and an app time-out look the
same in the log. It is a manual workflow that sends OTP codes and is never re-run automatically.

To classify a saved log: `python3 scripts/ci/classify.py job.log --step "<failed step name>"`.
