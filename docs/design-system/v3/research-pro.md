# ZANGAR Pro: V3 UX research and audit

Date 2026-12-30. Scope: Home Services (HS) and Beauty (BE) in `apps/zangar_pro`.
Evidence: test captures with fake data, rendered from the current tree (`design_shots_test.dart`,
`beauty_capture_test.dart`; the two `order_chat_shots_test` captures failed, so chat was not reviewed visually).
`S/` = `/tmp/claude-0/s/150774398508/scratchpad/pro-shots/` (temporary). Committed captures:
`docs/evidence/home-services/pro-v2/`, `design/verification/pro/`. No user interviews, analytics or device test:
findings are expert review plus code reading. Tap counts come from the code, not from a recording.

## 1. Main tasks today (HS)

| Task | Path | Taps | Screens |
|---|---|---|---|
| Accept from push | push, notifications opens job, Accept, confirm screen | 3 | 3 |
| Depart / arrive / start | button, full confirm screen with the same button | 2 each | 2 each |
| Share location | card on the en-route job | 1 | 1 |
| Navigate | map button, in-app map, directions, external app | 2 | 2 + external |
| Before or after photos | photo row, photo screen, camera, shutter, OK, back | about 5 each | 2 + camera |
| Price on site | propose, add line, form, save, send, preview, send | about 5 + typing | 4 |
| Complete | Finish, final report, Continue, confirmation, Confirm, success | 3 | 4 |
| Confirm money received | button, confirm screen | 2 | 2 |

A full visit with one estimate line and photos is about 30 taps over about 14 screens. Five status changes cost
about 11 taps; one per change is achievable.
BE: accept 2 taps (card, Accept, `S/detail-light.png`), start similar, complete adds a dialog.

## 2. UX problems

| # | Sev | Problem | Evidence |
|---|---|---|---|
| 1 | Blocker | Current job is not first. Home opens with a large availability hero and four counters; the next job is at or below the fold, a new order banner adds more. No call, route or status action on Home. | `S/pro10.png`, `S/pro14.png`, `S/home-light.png` |
| 2 | Blocker | Every status step repeats itself on a full confirm screen. Routine confirmations get ignored [3]. | `S/pro22.png`, `job_screen.dart` `_confirmThenRun` |
| 3 | Blocker | Location sharing is foreground only: it stops while the specialist is in an external navigator, so the client loses them during the trip. | `location/location_sharing.dart` class doc |
| 4 | Major | The six-step vertical stepper fills the job screen and pushes address, client and call below the fold. | `S/pro29.png`, `S/pro31.png`, `S/pro33.png` |
| 5 | Major | Data the API already returns is not shown: client's problem photos, `urgent`, work stages, master comment. | `openapi.yaml` `ProJob`, `/problem-photos`, `/work-report`; no use in `lib/` |
| 6 | Major | «Добавить доступное время» only opens the on/off availability sheet. No time is added. | `S/pro57.png`, `schedule_screen.dart` `_openAvailabilitySheet` |
| 7 | Major | Completion shows two near-identical summaries, then a success page with payment below it. Money collection, the next real task, is last. | `S/pro53.png`, `S/pro54.png`, `S/pro55.png` |
| 8 | Major | No offline path: the job list is not cached and a status action fails without signal (stairwells, basements). Only chat caches, and photos have a retry queue. | `jobs/jobs_api.dart`, `jobs/chat_services.dart` |
| 9 | Major | 200% text, KK, 320 dp: the hero fills the whole screen and tab labels truncate. | `S/pro10_320.png` |
| 10 | Major | HS and BE are two separate apps inside one: a specialist with both cannot see one day, so visits can collide unnoticed. Switch takes a row on every root screen. | `S/home-light.png`, `S/calendar-light.png` |
| 11 | Major | Estimate on site is four screens of forms while the client waits; no recent or preset lines. | `S/pro38.png`, `S/pro39.png`, `S/pro41.png` |
| 12 | Major | Same object looks different: HS order card has no price and a different action set from the BE card; HS detail titles change by status. | `S/bookings-light.png`, `S/pro16.png` |
| 13 | Minor | Placeholder map block with a lone pin takes space and looks broken. | `S/pro29.png` |
| 14 | Minor | Flat visual language: white cards of equal weight, violet used for status, action and decoration, so priority is unclear. | sheets above |
| 15 | Minor | «Мой график» has three tabs that partly repeat Calendar and the availability switch. | `S/pro59.png` |

Keep: honest data, masked client names, platform calls, realtime refresh, dark theme, upload retry, RU/KK/EN.

## 3. Best practice (principles, not copies)

- One primary action per trip stage, in a fixed bottom position; slide to start and complete [1].
- One-handed grip is the commonest observed (49%); put frequent actions low and centre, avoid top corners [2].
- Do not confirm routine actions; keep specific confirmations for consequential ones; prefer undo [3].
  ZANGAR's state machine has no reverse step, so use a deliberate gesture instead of undo.
- A drag control needs a single-tap alternative (WCAG 2.2 AA 2.5.7) [4]; targets at least 24 px (2.5.8) [5].
  Pro should use 56 dp for primary and 48 dp for everything else.
- An in-progress job belongs in an ongoing notification (Android Live Updates; iOS has Live Activities) [6].
- Field workers need the job's information first and each stage usable with weak signal [7].
- Appointment apps give staff their own calendar, breaks and time off, and a glanceable next visit [8].

Sources:
[1] https://www.uber.com/nz/en/drive/basics/how-to-take-trips/
[2] https://smashingmagazine.com/2016/09/the-thumb-zone-designing-for-mobile-users
[3] https://www.nngroup.com/articles/confirmation-dialog/
[4] https://www.w3.org/WAI/WCAG22/Understanding/dragging-movements.html
[5] https://www.w3.org/WAI/WCAG22/Understanding/target-size-minimum.html
[6] https://developer.android.com/design/ui/mobile/guides/home-screen/live-updates
[7] https://www.skedulo.com/blog/what-do-field-service-techs-want-in-mobile-app.md
[8] https://biz.booksy.com/en-us/features/calendar-scheduling

## 4. V3 information architecture

Principle: **the app is the current job**. Everything else is one tap away and never in front of it.

Bottom navigation, 4 tabs (from 5):

| Tab | Content |
|---|---|
| Сегодня | Current job card with its action, then today's timeline, new assignments on top |
| Расписание | Day / week / month, company hours (read only), history and search (absorbs «Заказы») |
| Доход | Received today and in the period, awaiting confirmation, list |
| Профиль | Identity, rating and reviews, settings, security, help |

- Availability: compact on/off pill in the Today header (56 dp hit area), expanding only when off.
- Notifications: bell stays; a push opens the job itself, not the notifications list.
- Both domains: one merged timeline with a domain mark on each item; filter chips replace the global switch.
  Client-side merge of the two APIs; a failing service shows its own notice and does not hide the other.
  Availability stays per domain (two APIs), shown as two rows in the expanded pill.
- Persistent «current job» bar above the tabs when the user is elsewhere.

Variants to draw for Today and job detail, scored on: taps to next status, next action visible without scroll,
one-thumb reach, KK at 200% text.

| Variant | Idea | Expected trade-off |
|---|---|---|
| A. Job stack (recommended) | current job hero card with stage bar, call / chat / route row, slide action; timeline below | best on all four; less dashboard data |
| B. Map first | full map with bottom sheet | strong en route, weak for BE and on-site work; map points are optional |
| C. Agenda | day timeline, actions inline on the current row | best for BE, small targets, action position moves |

## 5. Redesigned flows

- **Status**: one bottom slide control per stage (depart, arrive, start, finish), haptic and success
  state in place; a single tap arms it and a second tap confirms. No confirm screens. Decline and cancel keep a
  full screen with a reason. Accept is a plain tap. 409 refetches and explains, as today.
- **Depart**: the slide opens a sheet: share location (opt-in, still off by default) and open the navigator
  (preferred app remembered). Two taps after the slide.
- **Job screen**: header (service, time, urgent, price if approved), address with route, client with call and
  chat, problem photos and note; a thin 5-segment stage bar, timeline on tap. Sections change with the stage.
- **Photos**: camera opens directly from a tile, multi-shot, upload in background. About 3 taps.
- **Price**: one sheet; line list with inline quantity, recent lines kept on the device, sticky total and send;
  preview is the sheet's expanded state.
- **Finish**: one review sheet (works, photos, total), slide to finish, then directly «Получить 6 100 ₸» with
  method chips, only for specialists the owner allows. Success state offers the next job and its route.
- **Weak signal**: last job list and current job cached encrypted; banner with last-updated time; server
  actions disabled with a stated reason until an idempotency contract exists.

## 6. Key screens to design first

All in light, dark, RU / KK / EN, and 320 dp at 200% for 1, 3 and 5.

| # | Screen | Content priority | Real data |
|---|---|---|---|
| 1 | Today, with current job | action, time and address, client, next items, availability | `/pro/jobs`, `/pro/appointments`, `/pro/me`, `/pro/schedule` |
| 2 | Today: new assignment / empty / off / offline | accept or decline with reason | same, `/notifications` |
| 3 | Job: accepted, en route, arrived | route, call, chat, problem photos, slide | `ProJob`, problem-photos, call, chat, location |
| 4 | Job: in progress | timer (`startedAt`), photos, stages, price, comment, finish | work-report, stages, photos, estimates |
| 5 | Price sheet | lines, total, client's decision | estimates (lines, PUT revise, withdraw) |
| 6 | Finish and get paid | summary, slide, amount, method | complete, payment, payment/confirm |
| 7 | Schedule (day, week, history) | timeline, gaps, company hours, search | jobs, appointments, schedule |
| 8 | Income | confirmed today and period, awaiting | payment per job; BE income as today |
| 9 | BE visit | time, client, service, price, accept / start / complete | `/pro/appointments/{id}`; no chat, call or add-on |
| 10 | Profile | rating, reviews, settings, help | me, reviews, support, disputes |

Visual direction: keep Manrope, Inter and the violet. Violet means action only; status colours carry state;
green is reserved for online and money received. One dominant card per screen, large tabular time and amount,
client problem photos as the main imagery, no decorative placeholders. Motion: stage bar advance, card
transition from Today to job, confirmed-slide morph; honour reduced motion.

## 7. Backend and platform changes

Required for the V3 layout and flows above: **none**. Existing endpoints cover them.

Required only for the named promise (do not draw it as working until built):

| Promise | Needs |
|---|---|
| Client tracks the trip while navigator is open | platform background location and permission copy; owner privacy decision (app work, existing endpoint) |
| Status actions queued offline | idempotency key or expected `version` on `/pro/jobs/{id}/{action}` |
| Block time / own breaks | schedule write API and company policy |
| Reply to review, BE chat or call, late / no-show | new APIs |

Optional: `GET /pro/jobs/{id}` (app reloads the whole list today); price or payment state on `ProJob`; income
summary endpoint (the app reads one payment per completed job, latest 40); push action buttons «Принять»;
ongoing notification / Live Activity for the active job; price-line catalogue per company.

## 8. Open owner decisions

Carried from the V2 audit (`design-v2/pro.md`): BE payment confirmation by salon or specialist; client identity
shown to BE specialists; specialist authority to reschedule. New: background location; merged HS and BE day.

## 9. Validate before Flutter

Clickable prototype, 5 specialists, one hand, outdoors: accept, drive, price, finish, collect money. Targets:
next action visible without scroll, at most 1 gesture per status, finish to money confirmed under 30 seconds,
no accidental status change.
