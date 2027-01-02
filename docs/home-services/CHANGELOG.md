# Home Services changelog (ZANGAR-HOME-SERVICES)

## 2027-01-02, fields for Control screens (asked by ZANGAR-CONTROL)

- Client orders (011) carry `city` (slug the order was created in), client reviews (013) `partnerName`, review list and card (077/078) `specialistName`. No customer identity is added to moderation.
- Notification channels (112) carry `noteCode` for localization.
- Retention cohorts (095) also carry `monthBps` for calendar months 1..3.

## 2027-01-02, conversion is not reported from incomplete views (found on DEV by ZANGAR-FIGMA, 4120%)

- `GET /api/v1/control/analytics/retention`: `conversionBps` is null when there are more booking requests than recorded service views. Views are app events, not sent without consent or for orders made outside the service screen.

## 2027-01-02, Control filters for returns, connection requests and reviews (asked by ZANGAR-CONTROL)

- `GET /api/v1/control/finance/payment-returns` takes `from`/`to` (creation time, `to` excluded), returns `totalAmountTenge` for the whole filter and, per return, `partnerName`, `serviceTitle` and `requestedByName` (only when an operator asked). No customer name: finance views expose no customer identity (Figma 127:250413).
- `GET /api/v1/control/specialist-requests` takes `partnerId` and `city` (companies with a service there) (Figma 127:246117).
- `GET /api/v1/control/reviews` takes `state=pending|hidden|published` and each row carries `state`: hidden means a moderator decided and it is not published (Figma 127:252009).

## 2027-01-02, the customer's marked masters

- `GET /api/v1/me/favorite-masters` (consumer; `lang`, `city`): the marked masters, newest mark first, in the Home master shape (CL-HS-022, «Мастера» tab). A marked master who cannot be booked in the city stays marked and is left out.

## 2027-01-02, Control reviews by company

- `GET /api/v1/control/reviews` takes an optional `partnerId` (the «Компания» filter of Figma 127:246153, asked by ZANGAR-CONTROL). Without it the list is unchanged.

## 2027-01-02, Control can add a city; city and banner writes work under the runtime role

- `POST /api/v1/control/cities` (CATALOG_WRITE, audited `city.create`): slug, names RU/KK/EN, centre, box; 409 `city_exists`; hidden unless `active` is true (Figma 127:246827, asked by ZANGAR-CONTROL). A city cannot be deleted and its slug cannot change. The platform city directory is loaded by import, so a new city shows as missing in the global reconciliation until it is imported there.
- Fix: the runtime role had only read access to `city` and could only set banner images, so `PUT /control/cities/{slug}` and `POST`/`PUT /control/banners` were refused by the database where the app runs under that role (DEV does). `runtime-grants.sql` now gives INSERT and UPDATE on both (no DELETE); `MigrationRoleIsolationTest` checks every table the code writes against the grants. Applied on DEV 2027-01-02 (DB run 53238759424, deploy 53238916205); DEV Smoke 53240386236 saved Almaty through Control. The banner endpoints were not called on DEV. ZANGAR-DB review, not blocking: the UPDATE grant is table-wide, so the role could also change `city.slug`; and reverting the code does not take the rights away (it needs an explicit REVOKE of INSERT and UPDATE, and of INSERT on `home_banner`).

## 2027-01-02, «Запланированы» in Control orders

- `GET /api/v1/control/orders?group=scheduled` lists orders not started yet (pending, confirmed, assigned, accepted), for the tab of Figma frame 127:246210 (asked by ZANGAR-CONTROL); `summary.scheduled` counts them. The older groups are unchanged.

## 2027-01-01, category required

- A service category is required: `POST /api/v1/partner/services` without `categoryId` is 422 `category_required` (owner decision 2027-01-01, relayed by ZANGAR-ORCHESTRATOR). Existing services without a category stay editable; an edit without `categoryId` keeps the stored one. No migration.

## 2027-01-01, direction names

- `/verticals` names and subtitles follow Figma V3.1 in ru, kk and en (V136): «Дом и ремонт», and the Beauty line «Волосы, ногти, брови». Texts changed in Control are kept. The frame with only Home Services also names climate; the server has one line, the shorter one. On DEV (ZANGAR-DB deploy 53112959928, 864e8a29).

## 2027-01-01, repeated Pro report

- A problem report or reschedule request sent again with the same words, while the first is unanswered, returns that request instead of a second one (QA-0022, Pro part). On DEV (ZANGAR-DB deploy 53112959928, 864e8a29); checked there by DEV Smoke 53125364883.

## 2027-01-01, no Identity call inside a profile transaction

- Changing the name or city no longer holds a database connection while Identity is asked for the phone (QA-0021). The response is unchanged. On DEV (ZANGAR-DB deploy 53112959928, 864e8a29).

## 2027-01-01, Home block order

- The common client Home layout follows Figma V3.1: popular, repeat, offers, masters, seasonal (V135). Layouts saved by an operator and city layouts are not changed. On DEV (deploy 53091302280); the screen order is not checked there.

## 2027-01-01, Control refund audit

- `POST /control/payments/{intentId}/refund` now writes the `finance.refund` Control audit row (QA-0012). The `Idempotency-Key` stays optional there: requiring it would break the contract.

## 2027-01-01, estimate history

- A revised estimate keeps the earlier versions (price, title, note, lines) in `previousRevisions` (V134, one column, no new grant). Closes audit item H-09. On DEV (deploy 53085342409); checked there by DEV Smoke 53125364883.

## 2026-12-31, specialist days off

- `GET/POST/DELETE /pro/time-off` and `/partner/specialists/{id}/time-off` (V133 `specialist_time_off`, whole days, no reason stored). No order is assigned and no time is offered inside a period; already assigned orders stay. New grant: the DEV run must apply grants. On DEV (deploy 53075721514); checked by DEV Smoke 53116899879 (`time_off`).

## 2026-12-31, company estimates

- A company (OWNER/MANAGER or the assigned STAFF member) proposes a price or extra work for its own order: `POST /partner/booking-requests/{id}/estimates`. Not on DEV yet.

## 2026-12-31, operator decides an unfinished order (owner decision, option A1)
- The customer can open a dispute while the order is in progress, not only after completion. The company can open one
  while the order is in progress (`POST /partner/booking-requests/{id}/disputes`, DISPUTES_WRITE, 201). One open
  dispute per order (409 `dispute_open`). `openedBy` in the dispute is `consumer` or `business`; the customer can
  withdraw only their own.
- Control upholds such a dispute with `orderAction` in `POST /control/dispute-cases/{id}/decision`: `complete` with
  `amountTenge` (the whole agreed amount) or `cancel`. No refund in the same call. Without it: 422
  `order_action_required`, also from `POST /control/disputes/{id}/resolve`. Wrong combination: 422
  `order_action_invalid`. Rejecting the dispute leaves the order in progress. Audited.
- The amount an operator sets appears in the estimates as an approved estimate and replaces earlier prices.
- 2027-01-01, owner decision: without `FINANCE_WRITE` (role `support`) the operator completes only for the amount the
  customer agreed to (approved estimate, or the fixed price with approved extra work); any other amount, or none
  agreed yet, is 403 `amount_needs_finance` and nothing is decided. Cancelling and rejecting are unchanged.

## 2026-12-31, final amount before completion (owner decision, variant A)
- An order without a fixed price is completed only after the customer approved an estimate: otherwise 409
  `estimate_required`, for the specialist and for the company. Extra work alone does not count. Fixed-price orders
  are not affected.

## 2026-12-31, moving an order
- An order whose assigned specialist is restricted or deactivated is not moved (409 `specialist_unavailable`); the
  company assigns another specialist first.

## 2026-12-31, specialist app requests
- A specialist can remove their own wrong work photo while the job is open (`DELETE /pro/jobs/{id}/photos/{photoId}`).
- The specialist's schedule also returns their own weekly hours (`ownDays`).
- The company's order history shows the time a specialist asked to move to and the reason code of a problem report.
- The specialist's job carries `agreedAmountTenge`, `paidTenge` and `paidAt`.
- No call session is opened for a completed or cancelled order (409 `invalid_state`).
- Payment endpoints of the specialist answer `account_restricted` / `specialist_deactivated` like the other Pro
  endpoints, instead of `not_a_specialist`.

## 2026-12-31, estimate decision
- A revised estimate is decided only with its `revision` (the Client app sends it); without one the server answers 409
  `estimate_revised`. An estimate that was never revised still accepts a decision without it.

## 2026-12-31, favourites
- Favourites list only services that can be ordered now; a hidden one stays saved and returns when it can.

## 2026-12-31, company revenue
- Team revenue includes directly received payments the company confirmed, net of returns, next to online settlement legs.
- Service analytics revenue is the agreed order amount less the promo discount, not the listed starting price.

## 2026-12-31, order amount
- Approved extra work is added to a fixed price instead of replacing it; an approved estimate still replaces the listed
  price. Payments, order history, promo codes and analytics now read one definition (`shared/OrderAmount`).
- Unchanged: a service without a fixed price and only extra work approved is charged the extra work alone (H-05).

## 2026-12-30, batch 2: photo confirmation
- Photo confirmation outside database transactions (QA-0021) was done in parallel by ZANGAR-SRE (#1123, #1131); those
  implementations are kept.
- A photo deleted while its confirmation runs leaves no cleaned copy behind (order, review, support, dispute).

## 2026-12-31, review follow-up
- Moving a pending order keeps its full decision window, and the deadline still never passes the visit.
- The service details page hides a service of a switched-off category.

Still open: replaying a create request after the order was moved does not compare the requested time; favourites still list
unapproved or switched-off services; a moved order can keep a specialist whom Control has restricted.

## 2026-12-30, batch 1: order integrity
- A specialist can no longer be given two jobs that overlap in time.
- Moving an order checks the assigned specialist's hours and other jobs; repeating the same move changes nothing.
- Repeating the create request after a move returns the order instead of `idempotency_key_reused`.
- A specialist restricted by Control does not count as staff.
- A late decision is refused and the automatic decline stays saved; the decision deadline never passes the visit time.
- Service rating and review count come only from published reviews; values typed by a partner are ignored.
- Switched-off cities and categories and services not approved by moderation are neither listed nor orderable.
- The company order list cut-off at 200 was fixed in parallel by ZANGAR-BUSINESS (#1107); that implementation is kept.
