# ZANGAR Product Design V3 — Visual QA report

File `7kPoFF8gwuCOJSOe2rkZzU`. Scope: pages "V3 — Client" (81:229, 133 frames), "V3 — Business" (81:238, 158 frames), "V3 — Pro" (81:237, 146 frames). "V3 — Control", shared components, other pages, the registry and app code were not edited.

## Method

- Script over all 437 frames: clipping, text outside parent, truncation, contrast on solid backgrounds, height of interactive component instances (48 minimum), frames off their parent, library default strings, reaction destinations.
- All 437 frames viewed as thumbnail montages. Flagged and changed frames re-checked at larger size (a sample, not every changed frame).
- The script audit ran before the fixes and was not repeated in full afterwards.

## Audit results before fixes

| Check | Client | Business | Pro |
|---|---|---|---|
| Truncated text | 0 | 1 (81:4068, below the fold) | 0 |
| Component touch targets under 48 | 0 | 0 | 0 |
| Broken reaction destinations | 0 | 0 | 0 |
| Contrast flags | 14 | 5 | 8 |

Contrast flags seen on review: disabled controls (about 2.8:1, exempt under WCAG), other-month calendar days at 3.46:1 (81:19376, 81:25457), and one false positive (status bar on a photo, 81:10132). Remaining clip and overflow flags are mostly horizontal carousels, chip rows and scroll bodies. No dark-mode or Kazakh overflow faults were seen.

## Fixed

### Client
- Bottom sheets partly off-screen: 81:7924 (in 81:7879), 81:10043 (in 81:9906).
- Designer notes visible in the UI hidden: 81:29337, 81:29811, 81:30001. Payment note rewritten without "DEV": 81:45414.
- Master name "Ержан Сагынов" changed to "Ерлан Садыков" (as in Business) on all occurrences.
- Company "Таза Үй" changed to "Мастер Дом" (company list 81:9811, master profile 81:36766, payee on 81:22985).
- Red emoji heart in favourites (81:29286) replaced with the text action "Убрать".
- "Опыт (лет): 7" to "Опыт: 7 лет" (81:36805). "Найдено 3 услуги" to "Найдено: 3" (81:9671).
- Salon tab "О салоне" was clipped; renamed "Инфо" (81:37468, 81:37554, 81:37636, 81:37710).
- Support topic chip "Другое" clipped: row now wraps (81:30105).
- Invite code screen: button disabled while the code is empty (81:38455).
- Prototype dead ends: Back added on 81:12492, 81:12223, 81:23975, 81:23420, 81:22766, 81:22684, 81:22885; also "Оставить заказ" (81:22761) and the dialog's "Назад" (I81:22918;77:514).

### Business
- Placeholder string "Имя" shown as a typed value: empty input with an example, button disabled (82:48062).
- Schedule grid line crossed the lane order count: header row 76 to 90 (81:18782, 81:18928, 81:19515, 82:57927, 82:46533, 82:46673, 82:46944, 82:47106).
- Cancelled order reused №1042 of another service: now №1036 (81:15695).
- "Алия К." to "Алия Н." (the client is Алия Нурланова).
- Master data aligned: experience 7 years, 38 reviews (81:20082, 81:20553).
- Staff list said "Приглашение отправлено" while the detail says expired: list now "Приглашение истекло" (81:19854).

### Pro
- Filter sheet 10 px off-screen (81:25901).
- "Ерлан Сапаров" to "Ерлан Садыков"; "Мастер Сервис" to "Мастер Дом"; "Салон «Айна»" to "Салон «Алма»"; "Алия К." to "Алия Н.".
- Profile aligned: 38 reviews, 7 years; reviews header "38 опубликованных отзывов · всего 40" (81:33414).
- Server-error button "Проверить подключение" to "Повторить" (81:39776).

## Open

### Data and terms
- Order numbers use three formats: Client "№Z-100214", Business "№1042", Pro "Z-100042". Pick one.
- The demo client's address is "ул. Абая, 10, кв. 25" in Client and "ул. Абая, 24, кв. 18" in Business and Pro.
- Client's salon is "Студия Lumi"; Business and Pro use "Салон «Алма»". This may be intentional (different salons).
- 81:19376 month view: the day list shows fewer orders than the "6 заказов" header. 81:25457 dots do not match the counts.
- Prototype: Pro 81:39650 (empty Today) is linked to but has no reactions of its own.

### Layout
- Scroll content cut at the fold, which needs a scroll check in the build: Business 81:469 (field "Должность"), 81:623 (field "Описание"); Client 81:17148, 81:17225, 81:17374; Pro 81:12866, 82:53932.
- Pro loading, error and some state frames (81:39581, 81:39713 to 81:40207) have no domain chip in the header, while 81:39650 has it. This is acceptable if the domain is unknown until data loads; confirm the rule.
- Rejected comparison variants were left as they are (Business 81:19045 has a truncated block "Замо"; Pro 81:6919).

### Screens that still look weak
- Client master profile 81:36766: small avatar, loose stack of facts, no hero or primary action. The most primitive screen of the set.
- Client payment 81:45406: a large grey placeholder box dominates. It needs the real provider form or a proper order summary.
- Map placeholders (Client and Pro), FAQ and privacy pages: unfinished in appearance.
- Client notifications 81:29339 and Business notifications 81:4514: "Прочитать все" floats without alignment to the list.
- Empty, error and invite-code screens (for example 81:38425): large empty areas and little guidance.
- Splash screens are very plain; Pro's (81:32662) also lacks the status bar the other apps show.

## Not checked

- English strings, 200% text scale, small and large device sizes.
- Contrast of text over photos or gradients.
- Prototypes were not played in presentation mode; only reaction destinations and dead ends were checked. Only 50 Client, 14 Business and 27 Pro frames have links, so most screens are not wired.
- Touch targets of plain text links (section header actions, trailing text actions) were not measured; only component instances were.
- Screen reader order, motion, and the Control page.

## Follow-up pass (2026-12-30): consistency and weak screens

Pages "V3 — Client", "V3 — Business", "V3 — Pro" only. Control, shared components, registry and app code were not edited.

### Data
- Order number: `№Z-100214` everywhere. The backend produces `Z-<6 digits>` from a sequence starting at 100001
  (`V18__client_checkout.sql`) and the apps print it after `№`. Business `№1042` is now `№Z-100042` (matches Pro);
  other short numbers were mapped the same way (`№0990` to `№Z-100009`).
- Beauty appointment number on Business: `№B-0214` to `№BK-100214` (backend format `BK-<number>`).
- Demo client address: `ул. Абая, 24, кв. 18` (KK `Абай к-сі, 24, 18-пәтер`). Client moved from `10, кв. 25`.
  `пр. Абая, 10` in a Business input was left: it is not the client's address.

### Redesigned
- Client master profile 81:36766: hero card, stat tiles, two service cards (linked to service details). The
  ServiceCard rating is hidden there.
- Client online payment 81:45406: order summary, amount breakdown, payment method, test-mode notice. The grey
  provider-form placeholder is gone. The real provider form is still not designed.
- Maps 81:12569 (Client) and 81:12992 (Pro): a drawn stand-in for provider tiles; no route line, ETA or distance.
- FAQ 81:30229: accordion with the four questions and answers from `strings_shell.dart`, plus a link to the
  existing support request screen (81:30060). That link is a new entry point the app's FAQ does not have.
- Privacy 81:29716: grouped rows. Legal document 81:29783: the six paragraphs of the repository draft
  (`strings_legal.dart`), marked as draft. No legal text was written.
- Notifications 81:29339, 81:4514, 82:49188: "Прочитать все" is now the section header action. Pro keeps its
  bottom button for one-handed use.
- Splash 81:7762, 81:250, 81:32662: brand background, logo, the app's own tagline (Pro keeps its line), loading
  dots; Pro now has the status bar.
- Empty, error and offline states on all three pages, and the invite code screen 81:38425: illustration built from
  library icons. The invite screen gained a line saying the code is one-time and the phone must match sign-in
  (taken from the Pro invite screen; confirm the rule).

### Still open
- No illustration where there is no room: Client checkout with no free time, guest profile; Business 009, 011, 097.
- The state illustration, map and accordion are local frames, not library components. The map, splash and some
  decoration use fixed colours, so maps have no dark variant.
- Changed screens were checked by screenshot (a sample of the state screens, not every one). The script audit,
  dark mode, KK and prototype playback were not rerun.
