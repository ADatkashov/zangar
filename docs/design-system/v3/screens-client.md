# V3 Client screens

Figma file `7kPoFF8gwuCOJSOe2rkZzU`, page **V3 — Client** (`81:229`). Frames are 390x844. There are 133 frames:
127 screens and states, plus 6 rejected variants. No other page, shared component, registry or app code was changed.
These are design proposals. Nothing here is implemented or has passed a design-conformance check.

## Sections and node ids

| Section | Screens (node id) |
|---|---|
| 01 Onboarding and sign-in `82:45673` | Splash 81:7762; Welcome 81:7781; City picker 81:7805; Sign-in gate sheet 81:7879; Phone 81:7925; OTP (6 digits) empty 81:7978, filled 81:8019, error 81:8066, Dark 81:8114; Registration 81:8161; Logged out 81:8217 |
| 02 Home `82:45674` | Returning 81:823; guest 81:939; scrolled 81:1046; Dark 81:1142; KK 81:1253; both directions, Beauty enabled (DEV only) 81:45491 |
| 03 Search, masters, sections `82:45675` | Start 81:9518; services 81:9613; masters 81:9714; companies 81:9811; filters 81:9906; nothing found 81:10044; Master profile 81:36766; section list 81:36827 |
| 04 Service details `82:45676` | Light 81:10132; Dark 81:10202; scrolled 81:10271; no photo, no reviews, negotiable 81:10336 |
| 05 Checkout `82:45677` | One screen 81:11895; Dark 81:12005; KK 81:12114; details open 81:12223; slot taken 81:12301; no time, no address 81:12404; address list 81:12492; address map 81:12569; Order placed 81:12649 |
| 06 Order hub `82:45678` | Waiting 81:17071; en route 81:17148; en route Dark 81:17225; estimate 81:17302; confirm work 81:17374; pay 81:17464; awaiting business 81:17554; paid, rate 81:17634; declined/cancelled 81:17716; dispute 81:17785 |
| 07 Order actions and payment `82:45679` | Manage 81:22607; cancel 81:22684; reschedule 81:22766; estimate 81:22832; decline price 81:22885; work result 81:22930; payment method 81:22985; pay 81:23050; claim dialog 81:23098; rejected 81:23133; refund 81:23196; history and documents 81:23243; dispute form 81:23353; dispute thread 81:23420; online checkout 81:45406, success 81:45448, failed 81:45469 |
| 08 Orders list `82:45680` | Active 81:23479; Dark 81:23584; completed 81:23679; cancelled 81:23767; empty 81:23850; guest 81:23916 |
| 09 Chat and review `82:45681` | Chat 81:23975; Dark 81:24025; closed 81:24075; review form 81:24118; sent 81:24215; my reviews 81:24237 |
| 10 Profile and account `82:45682` | Profile 81:28711; Dark 81:28862; guest 81:29009; edit 81:29102; addresses 81:29157; address form 81:29208; favorites 81:29286; notifications 81:29339; settings 81:29413; language 81:29525; theme 81:29570; notification settings 81:29617; marketing consent 81:29657; privacy 81:29716; legal 81:29783; delete account 81:29813; security 81:29852; payments 81:29931; support hub 81:30003, create 81:30060, tickets 81:30131, thread 81:30181, FAQ 81:30229; logout 81:30261 |
| 11 Empty, loading, error, offline `82:45683` | Home loading 81:36869, error 81:36954, offline categories 81:37016; offline 81:37122; stale data 81:37146; direction closed 81:37211; session expired 81:37244; order not found 81:37267; unsaved changes 81:37300 |
| 12 Beauty booking, **not activated in Production** `82:45684` | Catalog 81:37335; filters 81:37408; salon services 81:37468, masters 81:37554, reviews 81:37636, about 81:37710; time 81:37805; confirm 81:37901; slot taken 81:37950; pending 81:37989; completed 81:38049; payment disputed 81:38120; reschedule 81:38174; cancel 81:38233; review 81:38278; orders with appointments 81:38348; master invite code 81:38425 |
| 13 Rejected variants `82:45685` | Home B 81:1364, C 81:1468; Checkout B 81:12701, C 81:12771; Order hub B 81:17865, C 81:17915 |

Home Services booking is sections 04 and 05.

## Variants compared

| Screen | Kept | Rejected and why |
|---|---|---|
| Home | A: search first, photo categories, live order, popular cards with the price above the dock | B (two large direction cards): with Beauty off there is only one direction, and popular falls below the fold. C (activity first): good with an active order, but browsing falls below the fold |
| Checkout | A: one screen, inline slots, saved address preselected, chosen slot in the price bar | B (3 steps): more screens and taps. C (collapsed rows and sheets): hides the slots and adds taps per field |
| Order hub | A: status hero, stage bar, one primary action per state | B (map first): useful only en route and hides price and details. C (timeline first, as the current app): buries the required action |

Reference fault fixed: the popular-card price was below the fold. The hero is now shorter and the price shows above the
dock on Home 81:823, Dark 81:1142 and KK 81:1253.

## Prototype

Starting points: "Order a home service (RU, light)" at 81:823 and "Guest sign-in before checkout" at 81:7879.
Linked: Home, details, checkout, order placed, hub states, estimate, work result, payment, review and orders; manage,
cancel, reschedule, chat and dispute branches; bottom tabs and back arrows. Server-driven status changes are simulated by
tapping the status card. The links were set by script and were not clicked through in presentation mode.

## Coverage and checks

- Function inventory came from `apps/zangar_client/lib` and page `01 — Client`.
- Screens were reviewed as screenshots and the weak spots reworked (price below fold, clipped button, banner icons,
  dead app-bar actions, Beauty service selection and price bar, KK weekday labels).
- Dark: Home, service details, checkout, OTP, order hub, orders, chat, profile. KK: Home and Checkout only.
- Not checked: EN, 200% text, contrast audit, small and large devices.
- Not drawn: OS permission and passkey system dialogs, full-screen photo viewer, document (PDF) viewer, push deep link.

## Data and contract gaps (omitted, not invented)

- `HomeCategory` has an icon but no image. Photo categories need owner-approved bundled artwork or Control upload;
  the offline screen shows the icon fallback.
- `HomeCard` has no rating, so it is hidden. No master ETA (only position and update time). No voice call. No recent searches.
- Slot preview on service details is omitted: the slots endpoint needs an account. Guest slot selection needs a public
  endpoint and a security review.
- The gate sheet says the selection is kept after sign-in. That is client work still to build.
- No default-address flag (the design takes the last saved address).
- All content is sample data. Images are AI placeholders; Beauty salons reuse one photo.
- KK is not reviewed by a native speaker, and some KK strings are new.

## Deviations needing a decision

- One checkout screen replaces the current checkout plus confirm screen.
- A "Поиск" tab replaces "Сервисы" (needs owner approval, see `research-client.md`).
- Beauty, including "both directions" Home, is not activated in Production.

## Component gaps (built as local one-offs in this page)

Map; chat bubble and composer; photo upload tiles; gallery pager; toggle row; radio row; selectable service row;
status hero card; large-thumbnail result card; date/time picker; rating input; success screen; QR placeholder;
favorite toggle (text glyph used). The root app bar cannot hide its bell through `Show action`.
