# Beauty runbooks

Scope: the Beauty service (`services/beauty`). No step here changes another product.

## Switching the whole direction on or off

Flags are owned by the feature-flags service (ADR-023). An unknown key, an unset `FEATURE_FLAGS_URL` or an unreachable flag service means **off**.

| key | off means |
|---|---|
| `beauty.enabled` | no public catalog, no new booking or reschedule, no salon or Pro setup writes (`403 feature_disabled`). Existing bookings stay readable, cancellable and serviceable; Control keeps working; `GET /api/v1/public/status` answers `{"enabled":false}` |
| `beauty.partner_cabinet` | the whole partner API (`/api/v1/partner/**`) is closed |

`beauty.enabled` and `home_services.enabled` are seeded **on** by feature-flags migration V2, in every environment. The two directions are switched independently with `PUT /api/v1/control/feature-flags/{key}` (role `control`, audience `zangar-control-api`, subject listed in `ZANGAR_CONTROL_BOOTSTRAP_SUPER_ADMINS` of the flag service, audited). Feature Flags Deploy copies that list from Home Services DEV; if it is empty there, nobody can switch a flag. To launch an environment with a direction closed, switch it off after the migration and before the apps are exposed.

Rollout: Feature Flags Image, Feature Flags DB (`migrate`, applies V2), Feature Flags Deploy, then Beauty Deploy and Home Services Deploy. Before V2 is applied `beauty.enabled` is unknown, so everything in the first row is closed.

Guests have no token; the flag service evaluates exactly the two direction keys anonymously. When Beauty has no usable answer it stays closed but says so: `503 direction_unavailable` with `Retry-After` (also from `public/status`), not `feature_disabled`; it then asks once in the background and waits up to 3 minutes, and does the same at start. If it is unreachable, guest requests reuse the last "on" answer for `FEATURE_FLAGS_GUEST_MAX_AGE` (5 min). Answers are cached for `FEATURE_FLAGS_CACHE_TTL` (5 s), so a switch takes effect within that time.

### Home Services (`home_services.enabled`)

Off means: no public catalog or home feed, no new order or reschedule by client or partner, no order draft or photo upload, no partner or specialist setup writes (`403 feature_disabled`). Existing orders stay readable, cancellable and serviceable, every `DELETE` works, Control is never gated. There is no public status endpoint for this direction.

Unlike Beauty, Home Services is a live core service and only an explicit answer closes it: with `FEATURE_FLAGS_URL` unset, or the flag service unreachable before its first answer, it stays **open**; during a later outage it keeps the last answer. So a restart while the flag service is unreachable reopens a switched-off direction until the service answers. Answers and failed attempts are reused for `FEATURE_FLAGS_CACHE_TTL` (5 s); a sleeping free-tier flag service delays one request per TTL by up to 3 s.

`beauty.promo_codes` (salon promo codes, ADR-025) is not seeded and therefore off. Switch it on with the same `PUT /api/v1/control/feature-flags/beauty.promo_codes`; switching it off stops new codes and new applications, reservations already made are still honoured. Do not switch it on in PROD without the owner.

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

## Client name and phone shown to salons

The salon sees the client's name and a masked phone (`+7 *** *** 45 67`) on its own bookings; a specialist sees them on visits assigned to them. Control and other clients never do. The full number is not stored.

The values are read at booking time from the identity provider's UserInfo (`OIDC_USERINFO_URL`, by default derived from the issuer), and only when the app signed in with the scopes `zangar-profile` / `zangar-phone`. An unverified number is ignored. A booking never fails because of this: **fields empty** means missing scopes, an unreachable provider (log `userinfo unavailable` / `userinfo answered N`) or an account without name and verified phone.

Retention: erased `ZANGAR_CLIENT_CONTACT_RETENTION` (P90D) after a finished visit; declined and cancelled visits stop showing it at once. A client erases their own with `DELETE /api/v1/consumer/client-contact`. Account deletion reaches Beauty through `global/GlobalErasure` (`zangar.global.identity.enabled`). On DEV the channel is on (#1391, run 53177781996) and the whole path was checked once (run 53196557202, `beauty-dev-demo.yml` input `deletion`); PROD has no channel. Home Services DEV normally carries out no deletion (`ZANGAR_ACCOUNT_DELETION_EXECUTE=false`): the check needs it on with no grace period, which deletes irreversibly and needs the owner's permission each time.
