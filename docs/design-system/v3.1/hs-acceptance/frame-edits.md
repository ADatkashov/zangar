# ZANGAR-FIGMA: V3.1 frames added or changed since the port started (2026-12-31)

Asked for by ZANGAR-ORCHESTRATOR on 2027-01-02.

## Owner acceptance, 2027-01-02 (UTC)

Relayed by ZANGAR-ORCHESTRATOR (not typed to ZANGAR-FIGMA): the owner, after looking at pictures of 15 screens in the ORCHESTRATOR chat, wrote «да, принимаю все 15 макетов». Accepted are the frames of these screens only:

| Screen | Frame |
|---|---|
| CL-HS-012 | `127:103853` |
| CL-HS-013 | `127:103878` |
| BZ-HS-031 | `127:143233` |
| BZ-HS-047 | `127:142446` |
| BZ-HS-049 | `127:142489` |
| PR-HS-033 | `127:202450` |
| PR-HS-043 | `127:203136` |
| PR-HS-044 | `127:203148` |
| PR-HS-045 | `127:203160` |
| PR-HS-057 | `127:203425` |
| PR-HS-061 | `127:203922` |
| PR-HS-063 | `9645:248411` |
| PR-HS-082 | `9645:248505` |
| PR-HS-089 | `9613:84521` |
| CT-HS-081 | `9615:422269` |

No other frame or change listed below is accepted, and V3.1 as a whole is not accepted.
Source: the per-app records in `../client.md`, `../business.md`, `../pro.md`, `../control.md`.
Ids are RU light; the other five variants were changed the same way and their ids are in those records.
Fixes made during the earlier V3.1 QA rounds are not listed here.

## Second acceptance, 2027-01-02

Relayed by ZANGAR-ORCHESTRATOR (not typed to ZANGAR-FIGMA): asked in the ORCHESTRATOR chat «Принимаете ли вы макеты 1–11, макет биометрии и новый логотип?», the owner answered «Да, все». Shown in RU light:

| Screen | Frame |
|---|---|
| CT-HS-009 | `9615:422191` |
| CT-HS-053 | `9615:422230` |
| CT-HS-072 | `127:251977` |
| CT-HS-082 | `9630:427459` |
| CT-HS-085 | `9630:426787` |
| CT-HS-088, 089 | `9615:422217` |
| CT-HS-097 | `9615:422243` |
| CT-HS-099 | `9649:442352` |
| CT-HS-102 | `9615:422204` |
| CT-HS-109 | `9615:422282` |
| BZ-HS-067 | `9645:156020` |
| CL-HS-038, 040 (biometric sign-in) | `9664:179063` |
| Logo | `V3.1/Logo` `149:980605` |

Nothing else was accepted.

## Changes to existing frames

| Frame | Change | Asked by |
|---|---|---|
| Pro `127:203922` reviews | button «Мой рейтинг» (entry to `9645:248411`) | nobody asked for the button; added by me under the ORCHESTRATOR request to draw missing HS frames |
| Pro `127:203425` schedule day | days-off entry row `9613:85764` | ZANGAR-PRO asked for days-off frames; the row is my entry to them |
| Pro `471:334105` finished day | tab «Заказы» link only | missing HS frames (ORCHESTRATOR) |
| Pro `127:202450`, `171:365908`, `127:203136`, `127:203148`, `127:203160`, `127:203186`, `471:334080`, `471:334094`, `1357:512738` | completion gated on an approved amount | owner decision 2026-12-31 |
| Business `127:141527` order in progress | dispute row `9417:739989`; price proposal button | owner decision A1; ORCHESTRATOR (price proposal) |
| Business `127:143233` disputes | rows `9417:740003`, `9417:740016` | owner decision A1 |
| Business `127:143928` visit | final-amount buttons (`9415:143265`) | owner decision 2026-12-31 |
| Business `127:142489` master | days-off section | ORCHESTRATOR |
| Business «Команда», empty team `127:144563` | member row, chip link, spacing 8 to 5, flow starts | ORCHESTRATOR (missing HS frames) |
| Client `127:103664` estimate pending | button «Итоговая сумма после работ» | owner decision (final amount); entry added by me |
| Control phone catalog, support queue, geography, settings | add-service button, filter chip, geography chips, two rows | ORCHESTRATOR (missing HS frames) |
| Control «Ещё» menu and marketing list `9615:422269` | entries and chips | ORCHESTRATOR |
| Client `127:103853` estimate, `127:103878` work results (also `127:104084`, `171:414733`) | text: a changed amount must be approved again; «Итоговая стоимость» to «Согласованная сумма» | follows the owner's final-amount decision 2026-12-31; texts are mine |
| Control disputes queue `127:245697` | new queue item `9417:746020` (№Z-101069; Z-101071 for the conflict path). CT-HS-068 stays matched: it was compared with `127:245781` | owner decision A1 |
| Pro Today in progress `127:202450` (link), «details (arr)», «request sent (arr)», Section 17 | prototype reactions to `9625:87162`; section widened. No visual change to the screens | missing HS frames (ORCHESTRATOR) |
| Business «Команда» main frame (probably `127:142446`, not checked in Figma) | «Участники компании» row | ORCHESTRATOR (missing HS frames) |
| Component `127:100835` chat bubble | property Solid/Soft; screens unchanged | my own decision |

## New frames

| Frames | Asked by |
|---|---|
| Dispute on an unfinished order, Client/Business/Control sections «26», Control `9417:740259` | owner decision A1, ORCHESTRATOR |
| Business final amount and completion states | owner decision |
| Pro completion gate `9035:83583`, `9035:83638` | owner decision |
| Pro days off `9613:84520` | ZANGAR-PRO |
| Pro job in progress `9625:87162` | ORCHESTRATOR |
| Control phone lists `9615:422190` | ORCHESTRATOR |
| Control promo codes and campaigns `9630:426786` (drawn after the app) | ORCHESTRATOR for ZANGAR-CONTROL |
| Business price proposal and days off `9638:147279` (texts and actions from the app) | ORCHESTRATOR |
| Missing HS frames: `9645:156020`, `9645:156143`, `9645:248411`, `9645:248505`, `9646:433978`, `9647:596858`, `9649:442352`, `9649:443643`, `9647:596998`, `9647:597301` | ORCHESTRATOR |
| Client `9664:179063`, `9664:179130`, `9664:179197`, `9664:179264`, `9664:179331`, `9664:179398` security with biometric sign-in (drawn after the app; RU light `9664:179063` accepted 2027-01-02, see above) | ORCHESTRATOR |
