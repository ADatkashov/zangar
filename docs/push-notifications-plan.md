# Push notifications — architecture plan (interim polling shipped)

Date: 2026-12-14. Status: design only. No Firebase project exists yet, so no FCM code is
compiled in; this note records the agreed shape so wiring stays mechanical once the owner
creates the Firebase project.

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
3. **Payload**: `{notificationId, kind, orderNumber}` only — no addresses, names or prices in
   the push body; the app fetches details over its authenticated API after the tap.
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
