# ZANGAR Control V3 screens

Figma file `7kPoFF8gwuCOJSOe2rkZzU`, page `V3 — Control` (`81:6291`), built 2026-12-30 from the `V3 — Components`
library. Design only: not implemented, not tested with users. All names, numbers and amounts are sample data.
Existing pages (including `04 — Control`), shared components, the registry and app code were not changed.

149 frames: 130 desktop (1440×900) and 19 phone (390×844, names ending `m`/`n`). RU only. Dark: Today and Support.
Labels: "Компании" and "Специалисты" everywhere (overridden on instances; in Beauty too, where the app says "Мастера").
Numbers below are the frame prefixes `CT-V3-NN` in Figma.

## Home services

| Area: frames | Nodes (in frame order) |
| --- | --- |
| Sign-in 01, 01m; Today 02, 02m | `81:6292` `81:6335` `81:6383` `81:6667` |
| Disputes 03, confirm 04, resolved 05, phone 03m/03n | `81:8250` `81:8567` `81:8894` `81:16898` `81:17009` |
| Disputes resolved/rejected list 70 | `86:19086` |
| Support 06; problem orders 07 | `81:9192` `81:15790` |
| Company application 08, corrections dialog 117; specialist request 09 | `81:16122` `87:44442` `81:16394` |
| Reviews 10; analytics 71; complaints 72; complaint decision 73 | `81:16621` `86:19320` `86:19545` `86:19800` |
| Orders table 11, 11m; map 49 | `81:20734` `81:21172` `84:8958` |
| Order tabs 50–56: overview, estimate, executor, photos, communications, statuses, payment | `84:9200` `84:9452` `84:9745` `84:9980` `84:10175` `84:10424` `84:10650` |
| Order dialogs: cancel 57, reschedule 58, refund 59 | `84:10888` `84:10950` `84:11015` |
| Client 12, block 13; orders, addresses, reviews, disputes 60–63; unblock 64 | `81:21309` `81:21694` `86:17155` `86:17420` `86:17633` `86:17867` `86:18097` |
| Companies 14; card and performance 65; onboarding forms 69 | `81:21911` `86:18161` `86:18906` |
| Specialists 15; profile 133; services 66; history 67; account link 68 | `81:22250` `87:76720` `86:18403` `86:18620` `86:18857` |
| Specialist dialogs: edit 134, deactivate 135, restrict 136 | `87:76952` `87:77000` `87:77054` |
| Catalog: services 16, categories 17, geography 18, coverage 100 | `81:26489` `81:26831` `81:27165` `87:18740` |
| Service editor 99, facts 143; category form 118; zone editor 101 | `87:18496` `87:77665` `87:44541` `87:18951` |
| Home: blocks 19, banners 95, collections 96, offers 97, reset layout 142 | `81:27463` `87:17611` `87:17850` `87:18090` `87:77539` |
| Forms: banner 88, collection 89, offer 90 | `86:40062` `86:40294` `86:40492` |
| Marketing: overview 74, promos 20, campaigns 75, mailings 76, budget 77 | `86:37070` `81:27753` `86:37332` `86:37599` `86:37854` |
| Marketing: calendar 78, automation 79, company leads 80, market 81 | `86:38111` `86:38399` `86:38676` `86:38978` |
| Promo card 98, form 87, disable 116 | `87:18311` `86:39854` `87:44365` |
| Marketing dialogs 82–86: limit, spend, spend gate, new lead, observation | `86:39269` `86:39364` `86:39438` `86:39548` `86:39677` |
| Marketing dialogs 137–140: lead stage, contact, delete data, stop automations | `87:77116` `87:77207` `87:77283` `87:77366` |
| Finance: payments 21, payment details 144, returns 91, reconciliation 92 | `81:28070` `87:77765` `87:16677` `87:16949` |
| Finance: reports 93, payment mode 94, export 109, manual return action 110 | `87:17182` `87:17430` `87:43680` `87:43779` |
| Analytics: overview 22; clients, business, specialists, services 102–105 | `81:28445` `87:19164` `87:19389` `87:19606` `87:19823` |
| Analytics: finance 106, conversion and retention 107, reports 108 | `87:20040` `87:20250` `87:20521` |
| Settings 23–27: admins, audit, system, flags and infrastructure, security | `81:34307` `81:34654` `81:34930` `81:35240` `81:35532` |
| Settings dialogs: flag 111, window 112, invite 113, role 114, deactivate 115, maintenance 141 | `87:43853` `87:43962` `87:44078` `87:44183` `87:44274` `87:77445` |
| Notifications 28; Ctrl+K 29; no access 30; empty 31; loading 32; error 33 | `81:35744` `81:35927` `81:36108` `81:36250` `81:36409` `81:36606` |

## Phone queues and records

| Frame | Node |
| --- | --- |
| 119m Problem orders, 120m Support, 121m Company applications | `87:46692` `87:46826` `87:46924` |
| 122m Specialist requests, 123m Reviews | `87:47010` `87:47126` |
| 124m Order, 125m Client, 126m Company, 127m Specialist | `87:47265` `87:47396` `87:47506` `87:47618` |
| 128m Support conversation, 129m Company application, 130m Review decision | `87:47700` `87:47795` `87:47885` |
| 131m Beauty appointments, 132m Beauty salon | `87:48002` `87:48107` |

## Beauty direction (not activated in Production)

| Frames | Nodes |
| --- | --- |
| 34 overview, 35 salons, 36 salon profile, 37 salon form, 38 restrict dialog | `83:7088` `83:7357` `83:7640` `83:7893` `83:8101` |
| 39 salon specialists, 40 services, 41 history | `83:23586` `83:23832` `83:24106` |
| 42 appointments, 43 appointment, 44 reviews, 45 categories (read-only) | `83:24351` `83:24645` `83:24846` `83:25070` |
| 46 operators and audit, 47 invite dialog, 48 analytics | `83:25251` `83:25540` `83:25598` |

Prototype flow "Решение спора" starts at `81:8250`: decide, then confirm (`81:8567`) to the next dispute
(`81:8894`), or back. The links were read back from the file; the flow was not clicked through in presentation mode.
No other flows are linked.

## Where existing functions live

The library sidebar has no rows for every current section, so these are tabs or sub-pages: Specialists directory and
onboarding under Companies; Categories and Geography under Catalog; Banners, Collections, Offers and Marketing under
Home screen; Admins, Audit, System, Flags, Infrastructure and Security under Settings; Notifications and Events behind
the bell. Campaigns and mailings have no create or edit form because Control has none today.

## Not covered

- Commissions and partner payouts: the current app has them (commission rules, payouts view, accrual lines in order
  payment, finance export and reports). They are left out until the owner answers, so these functions are **not**
  designed.
- Phone: company and specialist directories, specialist request detail, settings, finance, catalog, marketing,
  analytics and all dialogs and forms. No 600–1199 px rail layouts.
- Dark beyond Today and Support; KK and EN frames; 200 % text; keyboard model (J/K, focus).
- Empty, loading and error states are drawn as patterns, not per screen.
- Contrast was not measured.

## Deliberate absences

- No client name or phone in disputes; no phone search; no support internal notes (no endpoint found); no permission
  list for other operators (only `/control/me` returns permissions); no client data in Beauty records.
- Overdue is shown only for support; other queues say "нет срока".
- No "keep hidden" review action (no contract decision found).

## Check against the API before Flutter

- Forms and dialogs follow the field labels in the app's strings; limits and required flags were not all checked
  against the server contracts.
- Table columns on the added tabs, chart series, lead stage names, operator audit wording and payment movement rows
  are examples. Verify every column exists in the response before building it.
- Queue counts and oldest age on Today need list reads; problem orders have no sort (newest first only), so "oldest"
  needs all problem pages or `GET /control/inbox/counts` (proposed, does not exist).
- Today and analytics figures must match dashboard fields; payment totals cover the latest 500 payments.
- Problem banner wording ("статус не менялся с 11:20") and its explanation assume more than `problemReason`.
- Support side panel shows order status, amount and payment; the queue row gives only the order number.
- Home preview, promo preview, notification template rows, integration purposes, shard and flag names are examples.
- Ctrl+K fans out to the existing list searches.

## Component gaps

No tabs, bar chart, side panel, dialog with form fields, map, calendar, photo grid, chat bubble or toggle list
component: these are local frames on tokens. Maps are placeholders. Selects are the Input component with a chevron.
The sidebar and NavBar components are Control-only, so Beauty hides or relabels rows and swaps one icon on instances.
A library update should carry the "Компании"/"Специалисты" labels and a direction-aware navigation.
