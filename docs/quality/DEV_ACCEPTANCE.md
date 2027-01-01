# DEV acceptance: Home Services and Beauty

"DEV is complete" means every row below is PASS on live DEV with synthetic data. ZANGAR-QA keeps this list and
judges it; a FAIL goes to the owning agent. PROD is out of scope.

Status: `PASS` (ran on DEV, evidence given), `FAIL` (ran, the product did not do it), `NOT RUN` (the check exists,
no result yet), `NO CHECK` (nothing exercises it on DEV yet: it is a gap, not a pass), `BLOCKED` (needs a decision).
Method: `API` = DEV smoke against the services, `UI` = the apps on the Android emulator. An API pass does not say
that a screen offers the action. `PARTIAL` means some of it passed. Numbers in "Evidence" are GitHub Actions run ids, dated 2026-12-31 unless said.

## Home Services

| ID | Scenario | Apps | Method | Status | Evidence | Owner if it fails |
|---|---|---|---|---|---|---|
| H01 | Sign in with phone and SMS code | all four | UI, API | PASS | UI sign-ins of the H19 runs; identity smoke 53016590823 | SECURITY |
| H02 | Client finds a service and places an order | Client | UI | PASS | 53016580926, order Z-100129 (run red: the emulator died after the order was placed) | CLIENT |
| H03 | Company accepts the order and assigns a specialist | Business | UI | PASS | 53021047616, Z-100129. Two earlier runs used an APK older than the walker (test error) | BUSINESS |
| H04 | Specialist accepts, travels, arrives, works, completes | Pro | UI | PASS | 53031481178 (accept to arrive), 53034266636 (work to completion), Z-100129, final sum 9 000 ₸ | PRO |
| H05 | Client sees the order as completed | Client | UI | PASS | 53035911420, Z-100129 listed as done with 9 000 ₸ | CLIENT |
| H06 | Client approves the final amount before completion (owner decision 2026-12-31), then reviews | Client, Pro | UI, API | PARTIAL | Approval in the apps: 53031481178 (proposed), 53033761665 (approved), completed afterwards. Review only by API (53015699435). Completion without approval is refused: 53116899879 (2027-01-01). Repeated in the apps on 2027-01-01, Z-100207: 53167872924 (Pro proposed 9 000 ₸), 53168546020 (Client approved), 53169185201 (Pro completed); the first two runs are red on outdated walker labels. Review in the Client app is not checked | HOME-SERVICES |
| H07 | Company cancels; the client sees it | Business, Client | UI | PASS | 52988796679, 52989328471 (Z-100122) | BUSINESS, CLIENT |
| H08 | Client cancels; company and specialist see it | Client | UI | NO CHECK | | CLIENT |
| H09 | Order is rescheduled | Client, Business | UI | NO CHECK | | CLIENT, BUSINESS |
| H10 | Company declines a new order | Business | UI | NO CHECK | | BUSINESS |
| H11 | Specialist refuses; company assigns another | Pro, Business | UI | NO CHECK | | PRO, BUSINESS |
| H12 | Dispute is opened and resolved | Client, Control | API | PASS | 53015699435, 53018183690 | HOME-SERVICES, CONTROL |
| H13 | A taken time slot cannot be booked again | Client | API | PASS | 53015699435, 53018183690 | HOME-SERVICES |
| H14 | Live updates reach the right roles and nobody else | all four | API | PASS | 53015699435, 53018183690 | HOME-SERVICES |
| H15 | Work photos upload and read back | Pro | API | PASS | 53015699435, 53018183690 | HOME-SERVICES |
| H16 | Notifications, addresses, profile, avatar, sessions, support, account deletion | Client | API | PASS | 53015699435, 53018183690 | HOME-SERVICES |
| H17 | Company registers, is rejected, resubmits and is activated | Business, Control | API | PASS | 53018183690 | BUSINESS, CONTROL |
| H18 | Promo code and marketing consent | all four | API | PASS | 53015699435, 53018183690 | GROWTH |
| H19 | Main screens of each app open with DEV data | all four | UI | PARTIAL | Client 53016580926, Pro 53016583414, Control 53016588106. Business 53016585746: employee profile, services and today summary not reached | each app's agent |
| H20 | Specialist's day off closes that day's slots and refuses a booking; removing it reopens them | Business, Client | API, UI | PASS | 53116899879 (2027-01-01). Adding and removing a day off in the Pro app: 53161037584 (2027-01-01) | HOME-SERVICES |
| H21 | Client rejects the company's amount on a started order and disputes it; only the operator's decision ends it, completed or cancelled (owner decision A1) | Client, Business, Control | API, UI | PASS | 53116899879 (2027-01-01). Operator decision in the Control app: 53168456176 (completed, Z-100198), 53168951366 (cancelled, Z-100199); the client and company screens after the decision are not checked. A dispute opened by the company and an approved company estimate are not checked | HOME-SERVICES, CONTROL |

## Beauty

Beauty is a product equal to Home Services and both launch together (owner decision 2026-12-31), so each counts the
same here.

| ID | Scenario | Apps | Method | Status | Evidence | Owner if it fails |
|---|---|---|---|---|---|---|
| B01 | Service is up, direction enabled, public catalogue answers, private paths refuse | - | API | PASS | 53018166688 | BEAUTY |
| B02 | Client books, salon confirms, client cancels | Client, Business | API | PASS | 53020416230 | BEAUTY |
| B03 | Salon adds a walk-in, specialist performs it, salon sees it completed | Business, Pro | UI | PASS | 53086855955, 53088285083, 53088626283 (visit BK-100006, 2027-01-01); first Pro attempt 53087627447 timed out at sign-in, rerun once | BEAUTY, BUSINESS, PRO |
| B04 | Client books a salon in the Client app | Client | UI | PASS | 53118288241 (2027-01-01), visit BK-100013 waiting for the salon's confirmation; the run is red because the walker did not return to Home afterwards | CLIENT, BEAUTY |
| B05 | Visit is rescheduled | Client, Business | API | PASS | 53187465569 (2027-01-01, `scenarios`: by the client and by the salon); app screens not checked | BEAUTY |
| B06 | Client reviews a completed visit | Client | API | PASS | 53187465569 (2027-01-01, `scenarios`: one review per visit, the salon reads it); app screens not checked | BEAUTY |
| B07 | Direct payment: client claims, salon confirms | Client, Business | API | PASS | 53187465569 (2027-01-01, `scenarios`: claim, reject, claim, confirm; 0% commission); app screens not checked | BEAUTY |
| B08 | "From" price: client confirms the final amount | Client, Business | API | PASS | 53187465569 (2027-01-01, `scenarios`: accepted, declined and unanswered proposals; completion without the client); app screens not checked | BEAUTY |
| B09 | Favourite salons, notifications, live updates | Client, Business, Pro | - | NO CHECK | favourite add, list and remove passed through the API (53187465569); notifications and live updates not checked | BEAUTY |
| B10 | Operator manages salons and admins | Control | - | NO CHECK | | CONTROL, BEAUTY |
| B11 | Client opens Beauty from the Client home and sees salons | Client | UI | PASS | 53081612991 (`--client-tour beauty`: home, catalogue with 2 salons, salon, free times; nothing booked) | CLIENT, BEAUTY |
| B12 | Salon declines a new booking | Business | API | PASS | 53187465569 (2027-01-01, `scenarios`); app screens not checked | BEAUTY |
| B13 | Salon cancels; the client sees it | Business, Client | API | PASS | 53187465569 (2027-01-01, `scenarios`); app screens not checked | BEAUTY |
| B14 | A taken time slot cannot be booked again | Client | API | PASS | 53187465569 (2027-01-01, `scenarios`: `slot_taken` for the same specialist and time); app screens not checked | BEAUTY |
| B15 | Salon registers and is approved | Business, Control | - | NO CHECK | | BEAUTY, CONTROL |
| B16 | Main Beauty screens of each app open with DEV data | all four | UI | NO CHECK | | each app's agent |
| B16 | Account deletion: a live visit holds it, then Beauty erases and sign-in is disabled | Client | API | PASS | 53196557202 (2027-01-01, `deletion`); app screens not checked | BEAUTY |

## How to run

The cross-app chains are in [README.md](README.md#cross-app-ui-e2e-on-dev). API checks:
`home-services-dev-smoke.yml` (with `business_onboarding` for H17), `beauty-dev-smoke.yml`, `beauty-dev-demo.yml`.
Keycloak allows the synthetic DEV numbers 50 SMS per phone per hour; runs are dispatched one after another.

## Seen on the way, to be checked by the owning agent

- Business, "Edit company" of a verified company shows empty "Public name" and "Phone" (run 53016585746): BUSINESS.
- Business analytics shows revenue 0 ₸ with 8 completed orders (same run). Check again once the backend of #1158 is
  deployed and the app is built after it: HOME-SERVICES.
- A company cancellation reads "Причина не указана" for the client and "Cancelled by company" for the company
  (runs 52988796679, 52989328471): CLIENT, BUSINESS.
- While an estimate of 9 000 ₸ waits for the client, "Документы заказа" shows "Смета 0 ₸" (run 53032198484): CLIENT.
