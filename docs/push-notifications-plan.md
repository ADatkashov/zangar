# Push notifications — architecture plan (interim polling shipped)

Date: 2026-12-14. Status REALIZED 2026-12-18: the owner created the Firebase DEV project and
registered all four Android apps. Server foundation merged in PR #571 (device lifecycle
V39, transactional outbox V40 with DB triggers on booking/application/dispute/support
events, bounded retry worker with backoff, real FCM sender behind the explicit
`NOTIFICATIONS_PUSH_ENABLED` opt-in; credentials from
`FIREBASE_SERVICE_ACCOUNT_JSON`/`GOOGLE_APPLICATION_CREDENTIALS_JSON`/
`FIREBASE_CREDENTIALS_JSON` raw or base64, or ADC). Client wiring lives in the shared
`packages/zangar_push` package (merged in PR #574; Firebase config comes from the standard
`android/app/google-services.json` of each app through the Google services Gradle plugin,
applied only when the file exists - no CI secrets; Android channel `zangar_main`). Beauty
has the same shape against its own events and tables (V7, merged in #574; independent
service, same Firebase project) but no Flutter app calls Beauty yet. Polling stays enabled until real DEV delivery is device-verified
per app.

## What exists today

- Server-side notification feed per role (`/me`, `/partner`, `/pro` notifications + read
  marking), fed by booking events. No delivery channel beyond the apps polling it.
- Business interim (this change): Overview and Queue silently reload every 45 s and on app
  resume when the entrypoint opts in (`autoRefreshInterval`); data stays visible during the
  reload and a failed reload keeps the old data. Pro/Client follow the same seam next.

## Target architecture (when the Firebase project lands)

1. **Device tokens**: `POST /me/devices` (and partner/pro equivalents, or one authenticated
   endpoint resolving the audience server-side) registering `{platform, token, app}` per
   subject; `DELETE` on sign-out. Tokens are credentials-adjacent: stored server-side only,
   never logged, rotated on re-register, pruned on FCM `UNREGISTERED` errors.
2. **Dispatch**: the booking-event writers that already append to the notification feed enqueue
   a delivery task (same transaction boundary problem as the outbox discussion — do not send
   FCM inside the booking transaction; enqueue `notification_delivery` rows and drain them from
   a bounded worker).
3. **Payload** (superseded 2026-12-19, see "Notification content" below): the data map carries
   routing ids only; the visible text is an event-specific title/body built from a closed set of
   fields. Addresses, phones, names, amounts and free text are never sent.
4. **Client**: `firebase_messaging` in the three consumer apps (Business/Pro/Client), token
   registration after sign-in via the existing Identity session, foreground messages routed
   into the same silent-refresh the polling interim uses, background tap deep-links to the
   order. `google-services.json` is **not** committed until the project exists.
5. **Rollout**: polling stays as the fallback while FCM ramps; the 45 s interval can relax
   (e.g. 5 min) once push delivery is verified per app on a physical device.

## Owner-gated inputs

- Firebase project + apps registered (Business/Pro/Client package names already exist in CI).
- Decision whether Control also gets push (operator devices — probably not for MVP).

## Not in scope

WhatsApp/Telegram order alerts (vendor decision alongside the SMS provider choice), web push.

## Notification content (2026-12-19)

**Single source of texts**: `PushTemplates` (home-services) holds every title/body in RU/KK/EN,
keyed by `domain:app:action`; no strings in the worker or the FCM provider. A template uses
`{order} {service} {when} {status}` and optional groups `[...]` that vanish when any placeholder
inside has no value, so missing data never leaves holes. The recipient locale is the device
locale registered by the app.

**Allowed fields** (the `Facts` record has nothing else): order number (`№Z-…`), service title
(localised `title`/`title_kk`/`title_en`), visit time (Asia/Almaty, today/tomorrow/date), coarse
status. **Never** rendered: address, phone, person names, prices, notes, dispute/support text.

**Privacy setting** `hide_details` (V41, `notification_preference`, API `hideDetails` on
`/api/v1/notifications/preferences`, per subject and app): title `ZANGAR` and a neutral line
("Order update. Open the app."); the category/priority still apply.

**Categories and priority** map to Android channels `zangar_orders`, `zangar_reminders`,
`zangar_support` (created by `zangar_push`; an app build without the channel falls back to its
default channel). Time-sensitive events are FCM `HIGH`. `collapseKey` and notification `tag` =
`eventId`, and the outbox is UNIQUE per (device, event): a re-send replaces, never duplicates.

**Reminders** (worker, not triggers): Business `decision_due` (deadline in 5 min), Pro `work_due`
(slot in 1 h), Client `visit_due` (slot in 2 h). Each is checked again at send time.

**Internal steps** are not pushed to the audience that must not see them: `photo_requested` is a
specialist step and is suppressed for the client.

**Audience and authorisation** are unchanged (V40 triggers + the ownership predicates in the
worker's recipient query); the template layer sits after them and cannot widen them.

**Extending to Beauty / future Super App services**: delivery infrastructure (device, outbox,
worker, FCM) is domain-agnostic. A new service registers its own catalogue under its own `domain`
key with the same `Facts` shape and calls `render`; the data map carries `domain` so the apps
route by it. Nothing in the catalogue of one domain can be rendered for another.

### Known gaps (no system event exists yet — not invented)

- Business: "assignment required" and "specialist not assigned in time" have no event.
- Control: SLA breach has no event; only disputes, reported problems and partner applications.
- A tap opens the exact order where the app has an order screen for that role; otherwise the
  role's notification list (see the matrix in NEXT_TASK.md).
