# Fraud engine

Home Services `trust` module (code on this checkout, 2026-12-31). It records explainable signals and can open a case for
a person. No rule blocks or restricts an account and nothing is charged. One rule can, only after an operator sets it
to `ENFORCE`, refuse one action. Not deployed or tried against real traffic. API:
`services/home-services/SECURITY_TRUST_API.md`.

Status: LOCALLY_VERIFIED (`IMPLEMENTATION_STATUS.md`).

## Flow

1. A scheduled job evaluates the rules in force (`zangar.fraud.evaluation-interval`, default 5 minutes); a database lock
   allows one evaluation at a time. The one-shot migration job does not start it.
2. A subject reaching a threshold inside the window gets one signal per rule version and window: rule, version,
   observed, window, threshold and the facts counted (time and an order, dispute or action reference, at most 20).
3. In `MANUAL_REVIEW` and `ENFORCE` a case is opened, at most one open case per rule and subject.
4. An operator with `SECURITY_MANAGE` marks it `CONFIRMED` or `FALSE_POSITIVE` with a mandatory reason. A record only.

## Modes

`DISABLED`, `MONITOR_ONLY`, `MANUAL_REVIEW`, `ENFORCE`. Every rule is seeded `MONITOR_ONLY`. `ENFORCE` is accepted only
for `client_booking_burst` (database constraint and API): a new order is refused with `429 booking_limit_reached` while
the client already has the threshold number of orders in the window. It lapses as the window moves, a retry of a created
order passes, and everything else stays available. It takes effect without waiting for the evaluation job. Orders placed
at the same moment in cities of different shards can both pass. The Client app has no text of its own for this code yet.

Each change of a rule is a new append-only version with reason and author, effective immediately and audited. There is
no approval step, preview or one-click rollback **[N]**; to go back, save the old values as a new version. New rule
types need code.

## Appeal

A refusal by the rule is temporary and creates no restriction; the person can contact support. An operator who decides
to restrict an account uses the account restrictions (`TRUST_PLATFORM.md`), which carry the appeal.

## Rules

| Key | Counts per subject | Initial mode | Can enforce |
|---|---|---|---|
| `client_booking_burst` | bookings created by a client | MONITOR_ONLY | yes |
| `client_cancellation_burst` | cancellations by the client | MONITOR_ONLY | no |
| `repeated_access_denied` | minutes in which the actor was refused | MONITOR_ONLY | no |
| `client_dispute_burst` | disputes opened by a client | MONITOR_ONLY | no |

Initial thresholds are in `V96__security_trust.sql` and `V124__antifraud_enforce_and_erasure.sql`; they are starting
values, not calibrated on real data. No rule reads names, age, sex, language, address or any other personal
characteristic.

## Data

Subjects are pseudonymous identity ids. Signals, rule versions and case history are append-only, with one exception:
when an account deletion is executed, its signals, cases and case history are removed, and nothing new is recorded
about it although its orders stay. The data export names these records as not included. `security_event` rows are
unchanged. Retention **[N]**.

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

## Before enabling ENFORCE on real traffic

Owner decision; false-positive rate measured in monitor mode; a Client app message for the refusal; a support answer for
refused clients. Turning it off is a new rule version in another mode.
