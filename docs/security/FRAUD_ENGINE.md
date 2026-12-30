# Fraud engine

Home Services `trust` module (code on this checkout, 2026-12-30). It is **monitor only**: it records signals and can open
a case for a person. It never blocks, restricts or charges anyone, and there is no enforcement mode. Not deployed or
tried against real traffic. API: `services/home-services/SECURITY_TRUST_API.md`.

Status: LOCALLY_VERIFIED (`IMPLEMENTATION_STATUS.md`).

## Flow

1. A scheduled job evaluates the rules in force (`zangar.fraud.evaluation-interval`, default 5 minutes); a database lock
   allows one evaluation at a time.
2. A subject reaching a threshold inside the window gets one signal per rule version and window, with a plain explanation
   (rule, version, observed, window, threshold).
3. In `MANUAL_REVIEW` mode a case is opened, at most one open case per rule and subject.
4. An operator with `SECURITY_MANAGE` marks it `CONFIRMED` or `FALSE_POSITIVE` with a reason. That is a record only.

## Rules

| Key | Counts per subject | Initial mode |
|---|---|---|
| `client_booking_burst` | bookings created by a client | MONITOR_ONLY |
| `client_cancellation_burst` | cancellations by the client | MONITOR_ONLY |
| `repeated_access_denied` | minutes in which the actor was refused | MONITOR_ONLY |

Initial thresholds are in `V96__security_trust.sql`; they are starting values, not calibrated on real data. Modes:
`DISABLED`, `MONITOR_ONLY`, `MANUAL_REVIEW`. Each change is a new append-only version with reason and author, effective
immediately. There is no approval step, preview or one-click rollback **[N]**; to go back, save the old values as a new
version. New rule types need code.

## Data

Subjects are pseudonymous identity ids. Signals, rule versions and case history are append-only. Retention **[N]**.

## Related controls outside the engine

These limit abuse directly and are not rules of the engine:

- OTP issue and attempt limits (`IDENTITY.md`);
- write and anonymous-read rate limits (`SECURITY_POLICIES.md`);
- client order block by an operator (`TRUST_PLATFORM.md`);
- Beauty limit of live bookings per client;
- marketing referrals: no self-referral, reward only after a completed order, a cap per referrer and operator
  revocation.

## Not covered

| Area | Status |
|---|---|
| Fake accounts, device or IP correlation | NOT_STARTED |
| SMS pumping detection in the engine | NOT_STARTED |
| Fake or coordinated reviews | NOT_STARTED |
| Specialist or company side abuse (fake completion, off-platform behaviour) | NOT_STARTED |
| Payment fraud (no payment provider connected) | NOT_STARTED |
| Beauty signals | NOT_STARTED |
| Alerts when a signal or case appears | NOT_STARTED |
| External fraud provider or machine-learning model | NOT_STARTED |

## Before any enforcement

Owner decision; false-positive rate measured in monitor mode; reason shown to the affected person; appeal and reversal
path; a switch to turn enforcement off; tests for each action.
