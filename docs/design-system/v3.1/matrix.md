# ZANGAR Design V3.1: Figma, Flutter and backend matrix

Read-only audit of `main` at `111a41d8`, made on 2026-12-30. No code, contract or Figma frame was changed, no test was run.

- Per app: [Client](matrix-client.md), [Business](matrix-business.md), [Pro](matrix-pro.md), [Control](matrix-control.md).
- Implementation order: [plan.md](plan.md).

## How to read and how far to trust it

- **Figma**: V3 frame numbers and node ids from `docs/design-system/v3/screens-*.md` (Pro "Orders" ids were read from the file).
  One row covers a group of frames with the same scenario; dark, KK and EN copies are not repeated. V3.1 pages were being
  built in parallel and are not mapped.
- **API**: every `METHOD path` was checked against `services/*/api/openapi.yaml`. "(not called by app)" means the path's last
  segment was not found in that app or in `packages/`. It is a text search, so it can miss dynamically built paths, and for
  generic segments (`confirm`, `accept`) it cannot prove that a call exists. Rows group calls by feature, not by widget.
- **Role**: parsed from `@PreAuthorize` in the Java controllers; `guest` is the GET allow-list of the security config.
  Company-role and operator permissions are in the notes and below.
- **Flag**: the server gates (`DirectionGate`) and the build switch needed to reach the API.
- **Tests**: files that exist and match the scenario by name and topic. It is not proof that each scenario or endpoint is
  asserted. Backend tests were not mapped.

## Flags and switches

| Switch | Effect | Default / Production |
|---|---|---|
| `home_services.enabled` (feature-flags) | Off: 403 on catalog and on new orders and setup; existing orders keep working; Control never gated | seeded `true` |
| `beauty.enabled` (feature-flags) | Off: 403 for discovery, new or moved bookings, salon setup; 503 if the flag service cannot answer | **seeded `true`** |
| `beauty.partner_cabinet` | Gates Beauty `/partner/**` | seeded `true` |
| `vertical` table (`/api/v1/verticals`, `/control/verticals`) | Which directions the Client offers, per city | `beauty` seeded `false`; only the Client reads it |
| `ZANGAR_BEAUTY_URL` build define | Empty: no Beauty at all in that app build | release workflows take `vars.PROD_BEAUTY_URL`; its value is unknown |
| `ZANGAR_FLAGS_URL` | Control flags screen | empty hides it |
| `ZANGAR_PAYMENTS_MODE` / `_PROVIDER` | `direct` or `online` | `direct` / `none` |

Risk: "Beauty off in Production" does not follow from the flag seeds. Before release check the Production flag row, that
`PROD_BEAUTY_URL` is empty (or the flag is off), and that Business, Pro and Control have no other way to show Beauty.

## In the code, missing from the mock-ups

Found by comparing the app folders with the V3 screen lists; a later V3 frame may exist under another name.

| App | Feature | Where |
|---|---|---|
| Client | Promo code entry component, referral screen | `marketing/code_input.dart`, `marketing/referral_screen.dart` |
| Client | Checkout confirm step (V3 merges it into one screen) | `checkout/confirm_screen.dart` |
| Client | App lock and passkey offer after sign-in, verified app links | `app.dart`, `verified_link_host.dart` |
| Business | Company members list and removal | `ui/members_screen.dart` |
| Business | Beauty month view (V3 says it has no salon month frame) | `beauty/calendar/period_views.dart` |
| Business | Busy calendar month mode (the switch is drawn, the month view is not) | `ui/employee_activity_screen.dart`, `ui/activity_calendar.dart` |
| Pro | Domain switch between Home Services and Beauty for dual accounts | `beauty/domain_switch.dart` |
| Control | Events feed, specialist account linking tools, CSV export on tables | `events/events_screen.dart`, `ui/specialist_accounts_screen.dart`, `ui/table/` |
| All | App lock (biometric) setting, diagnostics opt-in | `packages/zangar_app_lock`, `zangar_observability` |

## In the backend, not in the app (needs Flutter only)

| API | App that lacks it |
|---|---|
| Promo quote/apply/release `/me/marketing/...promo` | Client |
| `GET /booking-requests/{id}/work-report` (stages and master comment) | Client |
| Pro work report, stages, master comment, client problem photos | Pro (V3 frames 81:7216, 81:24541 show them) |
| Member invitations, role change, specialist link; `invitation/accept` | Business |
| Review complaint, partner promos and stats | Business |
| Verticals settings; partner member audit; some marketing AI/referral reads | Control |

## Shown in the mock-ups, not supported by code or API (needs backend or a design change)

| Mock-up | Gap |
|---|---|
| Client photo categories on Home | categories have an icon; an image upload exists for Control (`/control/categories/{id}/image`), whether `/me/home` returns it is unknown |
| Client popular card rating, master ETA, recent searches, voice call | no data or endpoint |
| Guest sees time slots before sign-in (Home Services) | `GET /services/{id}/slots` requires `consumer`; needs a public endpoint and security review |
| Default address | no flag |
| Completion act opened as a document, any PDF | only the estimate document can be fetched |
| Consent "accepted" record at registration | not stored server-side |
| Business atomic "accept and assign", assignment candidates, Today aggregate, order date ranges | not present; computed or two calls |
| Business support for a connected company | no entry in the app; see below |
| Business company time block (Home Services), company-created order, client base, review replies, chat, real telephony, schedule exceptions, district names | no contract |
| Business "data as of" offline banner, Pro "offline with last data" | no local cache |
| Business "accepted at 12:40", hub figures "to check / paid" | unverified against response fields |
| Pro document upload, "add available time", session list, problem photo, chat quick replies and attachments | no API (session list: `/me/security` is not used by Pro) |
| Pro earnings | API gives client payments, not specialist earnings |
| Beauty chat, call, add-on work; salon staff roles | no contract; one salon account |
| Control inbox counts and "oldest first" for problem orders, SLA outside support, bulk actions, saved views, sorting | not present (`/control/inbox/counts` does not exist) |
| Control permission list of other operators, internal client data in disputes, phone search | not exposed |
| Control campaign and mailing create/edit | Control app has no form; campaign POST/PUT exist in API |
| Maps with route and ETA in Client | unknown per screen; placeholders only in Figma |

## Role and permission rules the designs must respect

Company roles (Home Services, `GET /partner/access`; the server is the authority, 403 `insufficient_role`):

| Ability | OWNER | MANAGER | STAFF | VIEWER |
|---|---|---|---|---|
| See orders | all | all | assigned only | all |
| Confirm, decline, assign, reschedule, cancel | yes | yes | no | no |
| Job-site edits (stages, comment, estimate) | yes | yes | assigned only | no |
| Complete the order for the company | yes | yes | no | no |
| Services write | yes | yes | no | no |
| Company schedule write | yes | yes | own only | no |
| See finance and payments | yes | yes | no | no |
| Confirm/reject a payment, record and send returns | yes | yes | no | no |
| Payment methods and collectors | yes | **no** | no | no |
| Company profile write | yes | no | no | no |
| Members | manage all | invite STAFF/VIEWER | no | no |
| Disputes | read, write | read, write | read | read |

Who may confirm that money arrived (Direct Payment Mode): OWNER or MANAGER in Business; a specialist in Pro only if the
OWNER made them a collector (`403 not_collector` otherwise); in Beauty the salon account (`/partner/appointments/{id}/payment/confirm`).
The client only claims "I paid". Control never confirms an order payment; with `FINANCE_WRITE` it confirms or cancels returns.

Control operator roles (Home Services). Screens must hide or disable by permission, not by role name:

| Role | Permissions |
|---|---|
| super_admin | all, including `PARTNERS_MANAGE`, `ADMINS_MANAGE`, `AUDIT_READ`, `SECURITY_*`, `MARKETING_SPEND_CONFIRM` |
| support | clients read, addresses, block; orders; disputes resolve (also support queue, review publication, order cancel/reschedule); chat review; marketing read |
| finance | finance read/write; orders; clients read; marketing read/budget |
| catalog | catalog write (also verticals, geography, specialist edits); orders; marketing read/write/approve |
| analyst | analytics; orders; clients read; marketing read |
| marketing_admin / manager / analyst | marketing read plus write, approve, budget, partner leads as in `OperatorRole` |

So company applications and specialist requests are super_admin only. Beauty has its own operator table: super_admin;
support and finance (orders read); catalog (catalog write, orders read); analyst (analytics, orders read). Feature-flag
writes need the subject in `ZANGAR_CONTROL_BOOTSTRAP_SUPER_ADMINS`; shard registry needs `ZANGAR_REGISTRY_READERS`.

What a Beauty salon sees: its own appointments, with client name and **masked** phone, not for cancelled or declined visits;
erased 90 days after the visit (owner decision) or on the client's request (`DELETE /consumer/client-contact`). The
assigned specialist gets the same fields from the API, but the Pro app does not show them.
Control Beauty records carry no client data.

## What the designs need, topic by topic

| Topic | Today | Needed |
|---|---|---|
| Guest sign-in returning to the action | `auth/auth_guard.dart` runs the callback after sign-in; browse, catalog, home, geo are anonymous; favourite, order, salon favourite, Beauty confirm are gated. The server keeps order drafts per service | Keep the selected slot/address in the draft; the callback is lost if the process is killed (system-browser passkey); order of registration screen vs resumed action for a new user is unknown and needs a test. Design a return state, not a fresh Home |
| Consent at registration | Checkbox is required in `legal/registration_screen.dart`, terms are drafts, **server stores nothing**. Marketing consent is separate and stored | Endpoint with document version and timestamp; legal texts approved; consent unchecked by default; disabled button must not advance |
| Favorites | Services (`/me/favorites`), masters (`PUT/DELETE /me/catalog/masters/{id}/favorite`), Beauty salons | No favourite-masters list endpoint found: tab needs one or must be fed from Home |
| Reviews | One per completed order with photos; master/service public lists; Beauty review; Control moderation, complaints, replies | No edit/delete by author; partner cannot reply; company review list in Home Services not found |
| Passkeys | Keycloak via `zangar_identity`; Client and Control list/delete through `/me/security/credentials`; creation in system browser | System dialogs are not designed; row states: none, added, unsupported, failed. Phone OTP stays 6 digits |
| Attachments | Images only: order problem photos, job photos, dispute photos (client, partner), support photos (client), review photos, service gallery | No files/PDF, none in chat, Pro support, problem report. Size/count limits: take from OpenAPI per endpoint when building (not audited here). Design upload, retry, failed states |
| Documents | Client: list plus estimate document | Completion act endpoint if it must open; no specialist or company document upload |
| Chat Client and Pro | Text chat per order, receipts, unread, live over realtime; needs an assigned specialist; closed on completed, cancelled, declined, no specialist; Control reads with `CHAT_REVIEW`; no Business, no Beauty | Design empty, closed (with reason), send failed, offline |
| Location sharing | Pro opts in, foreground only, only while en route, stops on status change; Client, Business, Control read | Never imply background tracking; states: not shared, stale, denied, stopped |
| Support for connected companies | Business shows "support chat is not connected". Endpoints `/me/support-requests` accept role `consumer`, which every account has by default, and the app already uses them for a rejected applicant | A UI can reuse them, but Control would see a consumer request with no company context. Recommended: company-scoped support (backend: partner id, category, queue filter). Product decision |
| Commissions bps to percent | API and DB keep bps. Business and Control payment mode already show %. Control `ui/commercial.dart` (form, labels, history) and `setPayCommissionBps` in Settings still say bps | UI only: input percent with two decimals, convert `bps = round(percent*100)`, validate 0..100. No API change |
| Direct Payment Mode | Client pays the business outside ZANGAR (methods set by company), claims; business or collector confirms or rejects; returns are two-sided; commission 0; `online` needs provider and owner approval | No screen may suggest ZANGAR holds, moves or refunds money. Control "refund" applies to online payments only; for direct ones the server refuses and a return is recorded |

## Other findings that affect V3.1

- Status wording: `Выполнен` is used in Client, Business chips and timeline; `Завершён` remains in Control (`st_completed`,
  `act_complete`), Pro (`donePill`, Beauty `stateDone`), Business (`completeInfo`, `histCompletedTitle`), Client dispute step `thStepDone`.
- Pro tabs: the app says «Главная» and «Календарь»; the owner decided «Сегодня» and «Расписание».
- Client tabs in code: Главная, Сервисы, Заказы, Профиль (kept by owner decision).
- `screens-business.md` and `screens-pro.md` are older than the frames (audit docs say so); ids above may miss added states.

## Unknown

Production values of flags and `PROD_BEAUTY_URL`; whether response schemas carry every field the frames show (only paths were
checked); upload limits; Pro dispute/support behaviour for restricted accounts; whether `/me/home` returns category images.
