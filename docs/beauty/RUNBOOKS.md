# Beauty runbooks

Scope: the Beauty service (`services/beauty`). No step here changes another product.

## Switching the whole direction on or off

Flags are owned by the feature-flags service (ADR-023). An unknown key, an unset `FEATURE_FLAGS_URL` or an unreachable flag service means **off**.

| key | off means |
|---|---|
| `beauty.enabled` | no public catalog, no new booking or reschedule, no salon or Pro setup writes (`403 feature_disabled`). Existing bookings stay readable, cancellable and serviceable; Control keeps working; `GET /api/v1/public/status` answers `{"enabled":false}` |
| `beauty.partner_cabinet` | the whole partner API (`/api/v1/partner/**`) is closed |

Before the first deploy: `beauty.enabled` must be seeded in the feature-flags service, otherwise everything in the first row is closed.

Guests have no token and the evaluation endpoint requires one. Beauty asks anonymously and, if refused, reuses the last answer obtained for a signed-in caller for `FEATURE_FLAGS_GUEST_MAX_AGE` (5 min). After a restart with no signed-in traffic the public catalog stays closed until the flag service allows anonymous evaluation of `beauty.enabled`. Answers are cached for `FEATURE_FLAGS_CACHE_TTL` (5 s), so a switch takes effect within that time.

## Booking rules

| variable | default | meaning |
|---|---|---|
| `ZANGAR_BOOKING_MIN_LEAD` | `PT30M` | a client cannot book or move a visit closer than this |
| `ZANGAR_BOOKING_CANCEL_WINDOW` | `PT0S` | how long before a confirmed visit the client may still cancel or move it (`PT0S`: until it starts) |
| `ZANGAR_BOOKING_START_EARLY_WINDOW` | `PT30M` | how early a visit may be started or completed |
| `ZANGAR_BOOKING_PENDING_TTL` | `PT0S` | unanswered requests expire after this (`PT0S`: only when their time comes) |
| `ZANGAR_BOOKING_MAX_LIVE` | `10` | upcoming live bookings per account |

These are platform-wide. Per-salon values need a schema change.

Symptoms: `too_early`, `cancel_window_closed`, `booking_limit_reached`, `has_active_bookings`, `schedule_conflicts_bookings` are expected refusals, not incidents. For the last two the message lists the booking numbers the salon has to move or cancel first.

## Requests are not expiring

The job runs every minute on every instance (`zangar.booking.expiry.interval`) and is safe to run concurrently. Check the log line `expired N unanswered booking requests` and the counter `zangar.beauty.appointment.transitions{action="expire"}`. An expired request is `cancelled` with `cancelled_by_role = 'system'`.

## Clients receive 429

`rate_limited` with `Retry-After`. Limits are per instance and per minute: `ZANGAR_RATE_LIMIT_PUBLIC_READS` (120, per client address) and `ZANGAR_RATE_LIMIT_BOOKING_WRITES` (20, per account); `0` disables one. Watch `zangar.beauty.rate_limited{bucket}`.

The client address is the entry `ZANGAR_RATE_LIMIT_PROXY_HOPS` (1) from the right of `X-Forwarded-For`. Verify it on the real edge after deploy: if every guest shares one counter, the number of proxies is higher than configured.

## Metrics

- `zangar.beauty.appointment.transitions{action,actor}`: committed booking changes, including `create`, `cancel` and `expire`.
- `zangar.beauty.rate_limited{bucket}`: refused requests.
- HTTP latency and error rate: the standard `http.server.requests`.

Signals worth alerting on: a rise of 5xx; `create` dropping to zero while traffic continues (check the flags and schedules); a steady rise of `expire` (salons are not answering).

## The app does not refresh by itself

There is no socket. Apps poll `GET /api/v1/{consumer|partner|pro}/realtime/events?cursor=`. Without a cursor the current position is returned; `reset: true` means re-read every screen. Events younger than `zangar.realtime.settle` (30 s) are delivered repeatedly by design and dropped by id on the client.
