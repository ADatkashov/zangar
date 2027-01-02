# ZANGAR V3 Control: final UX audit

Date: 2026-12-30. Figma file `7kPoFF8gwuCOJSOe2rkZzU`, page `V3 — Control` (`81:6291`). Design only: no app code, no
other Figma page and no commit. Judged as an operator working all day (support, moderation, disputes, finance,
security). Not user testing.

**How it was walked.** Presentation mode cannot be run from the tools used here. Each scenario was followed through
the actual prototype reactions, frame by frame, with screenshots of the steps. Nobody clicked it in the player.

## Prototype links (main flow, RU light)

Base: `https://www.figma.com/proto/7kPoFF8gwuCOJSOe2rkZzU/?page-id=81-6291`

| Flow | Start node | Link |
| --- | --- | --- |
| Sign in, desktop (main) | `81:6292` | https://www.figma.com/proto/7kPoFF8gwuCOJSOe2rkZzU/?page-id=81-6291&node-id=81-6292&starting-point-node-id=81-6292 |
| Sign in, phone | `81:6335` | https://www.figma.com/proto/7kPoFF8gwuCOJSOe2rkZzU/?page-id=81-6291&node-id=81-6335&starting-point-node-id=81-6335 |
| Dispute decision | `81:8250` | https://www.figma.com/proto/7kPoFF8gwuCOJSOe2rkZzU/?page-id=81-6291&node-id=81-8250&starting-point-node-id=81-8250 |
| No access | `81:36108` | https://www.figma.com/proto/7kPoFF8gwuCOJSOe2rkZzU/?page-id=81-6291&node-id=81-36108&starting-point-node-id=81-36108 |
| Loading and error | `81:36409` | https://www.figma.com/proto/7kPoFF8gwuCOJSOe2rkZzU/?page-id=81-6291&node-id=81-36409&starting-point-node-id=81-36409 |
| Beauty, phone | `87:48002` | https://www.figma.com/proto/7kPoFF8gwuCOJSOe2rkZzU/?page-id=81-6291&node-id=87-48002&starting-point-node-id=87-48002 |
| Growth and AI (pending #1064) | `91:75275` | https://www.figma.com/proto/7kPoFF8gwuCOJSOe2rkZzU/?page-id=81-6291&node-id=91-75275&starting-point-node-id=91-75275 |
| Commission rule, online-mode example | `91:65181` | https://www.figma.com/proto/7kPoFF8gwuCOJSOe2rkZzU/?page-id=81-6291&node-id=91-65181&starting-point-node-id=91-65181 |

Other starting points (same order: sign in desktop, sign in phone, dispute): RU dark `93:273339`, `93:273356`,
`93:273467`; KK `93:228348`, `93:228365`, `93:228476`; EN `93:186718`, `93:186735`, `93:186846`.

## Scenarios and action counts (desktop, clicks only; typing not counted)

Counted from Today. Sign-in adds 1 click (the credential and code page is external and not designed).

| Scenario | Path | Clicks | Result after the audit |
| --- | --- | --- | --- |
| Sign in | Sign in, Today | 1 | Works |
| Today triage | Queue row or KPI tile | 1 | Rows and tiles were dead; wired |
| Order investigation | "Start here" item, tabs (1 each), Cancel, Confirm | 3 | Cancel from problem orders opened the overview; fixed, with a result state |
| Order by search | Search, result | 2 | Results were dead; wired. Close returns to where search was opened |
| Dispute decision | Disputes row, Make decision, Confirm | 3 | Desktop worked; phone decision was a dead end; fixed |
| Support reply | Start item, Send | 2 | Send, Assign to me and Open order were dead; wired |
| Company moderation | Queue row, authority checkbox, Approve | 3 | Approve and Reject were dead; wired, reject dialog added. Checkbox is drawn pre-ticked and not wired |
| Specialist and review moderation | Queue row, Approve or Publish | 2 | Were dead; wired |
| Commissions and payouts | Finance, Commission or Partner payouts | 2 | Works (Direct Payment Mode, 0%) |
| Refund | Finance, Issue refund, Confirm | 3 | Button was dead; dialog for payment 1049 and result added |
| Security incident | Security and Trust, Incidents, Assign (change status: +2) | 3 | Assign and Change status were dead; wired |
| Maintenance mode | Settings, System, switch, confirm | 4 | "Run check" opened the maintenance dialog; the switch opens it now, the check shows a result |

## Findings and fixes

### Blocker (main action did nothing or did the wrong thing)

- Today: queue rows and KPI tiles not wired (desktop and phone).
- Support reply, Assign to me, Open order; company and specialist approve and reject; review publish; refund;
  CSV export on finance; incident assign and status; search results; phone dispute decision, reply, approve, publish,
  cancel and reschedule: not wired.
- Problem orders "Cancel order" led to the overview, not the dialog. Settings "Run check" opened maintenance mode.

All fixed in the four language and theme sections.

### Major

- Actions had no visible outcome: 26 result-state and dialog frames added per section (status, buttons and amounts
  change, with a confirmation message).
- Dispute 1057 (scratched wardrobe door) showed two faucet photos. Other wrong or duplicated photos: review 1038,
  support request 1049, service catalogue, Home blocks, order photo report ("before" showed the finished faucet).
  Replaced with existing images; the support photos block is hidden (the request has none).
- Table rows in Orders and Finance used a 1 px divider as the hotspot; the whole row is the target now. Order side
  panel tabs and problem-order tabs were not wired.
- The empty dispute explanation field looked filled (bold dark text); it is a muted placeholder now.
- The success message covered the refund field on the next dispute; it now sits over the queue column.
- Operator note field had no save button (the app has "Add note"); added.

### Minor

- Finance filters floated in the middle of a second row; left aligned (main and size frames).
- 11 px text raised to 12 px (112 layers).
- Empty, error, no-access and empty-payouts states used an icon in a circle; they use the V3 illustrations now.
- The "Adaptive" section overlapped the last rows of the RU light section; moved below. Sidebar now fills the 1920
  frames.

## Checks after the edits

| Check | Result |
| --- | --- |
| Frames | 815: 197 in each of RU light, RU dark, KK, EN, plus 27 size frames (new frames: 104) |
| Contrast (solid backgrounds), text under 12 px, Title/Value placeholders | 0 on all sections |
| Button height (48 phone, 36 desktop) | 0 below |
| Clipped text | Only street labels at the map edge (order map frames), intended |
| Russian text left in EN | Only data in language columns and the language switcher |
| Prototype graph per main section | 0 broken links, 0 unreachable, 0 frames without a way out |

After the last two small edits (payment row status, one "Open company" link) only the new and edited frames were
re-checked, not all 815. Checks skip disabled states partly, text on photos and content behind dialogs.

Screenshots reviewed: main scenarios in RU light; samples in dark, KK and EN; 1920, 1280, 1024, 768, 390 and 200%.
Sizes and 200% exist in RU light only.

## Product assessment

Strong: calm, consistent layout, clear queue counts, the three-column case view (list, case, context) is competitive,
honest payment-mode messaging, good dark theme and reflow. Weaker than strong commercial consoles: no bulk
selection, no saved views or column sorting, keyboard shortcuts only for search, most filters are pictures of
filters, and large empty areas in sparse tables at 1920. Today could show deadlines for more than support, but the
data has no SLA for other queues.

## Remaining

- Not wired: most filter chips and dropdowns; status chips on Orders (except Problems); pagination; phone order tabs;
  "Return for corrections", "Reject" on the phone company screen; "Hide" and "Resolve complaint" on the phone review;
  "Change priority"; "View logo"; "Open order" on reviews; disputes "Reject" outcome and "Export CSV"; language
  buttons on sign-in; queue items inside lists (only the first item is drawn open).
- Disputes have no link to the order (the app has none either; the only full order drawn is №1071).
- "Open order" on support 1049 leads to order №1071, the only order detail drawn.
- "Cancel" and "Reschedule" share one dialog for the problem list and the order card and return to the order card.
- Dialog fields are static; input validation states are only drawn for the refund.
- At 1024 the full sidebar stays; no collapsed rail.

Owner decisions pending (left as is): double "ZANGAR Control" on desktop Today (mirrors the app); "bps" on
commission screens; the new logo is not approved and not used.

Design goes beyond the app and needs work or a decision: compact brand on phone Today; finance tab scroll cue;
commission and payout tabs in direct mode (owner decision); "Open order" from support; confirmation messages with
these texts. "No access" shows the permission code `CLIENTS_READ`; a readable permission name would be better.
Frames marked "pending #1064" were not compared with the merged code.

## Unverified

Presentation mode, hotspot feel and scroll behaviour; screen reader and keyboard; KK and EN wording by native
speakers; visual review of every frame at full size; rights to ship the generated images; Flutter (not implemented,
no analyze or tests run); all names, counts and amounts are sample data.
