# ZANGAR Design V3.1 — Final Validation brief

Source: owner task of 2026-12-30. Not a new redesign: keep the V3 concept, fix defects, finish the prototypes.
Figma 7kPoFF8gwuCOJSOe2rkZzU. V3 pages stay untouched; all work goes into the "V3.1 — *" pages (see setup.md).

## Owner decisions
- Pro tabs: «Сегодня», «Заказы», «Расписание», «Доход», «Профиль».
- Commissions shown in percent; no "bps" in any UI (backend keeps its representation).
- One "ZANGAR Control" brand, in the sidebar; the main area shows the section name.
- One "Z" logo concept for all four apps; final icon and lockup variants are prepared for owner approval.
- Completed order status is «Выполнен» in all apps (KK «Орындалды», EN "Completed"), Control included.
- Direct Payment Mode, 0% commission, until a payment provider is connected. No bank operation may look as if
  the platform performs it.
- Beauty is prepared for a joint launch with Home Services but stays off in Production (DEV prototypes include it;
  Production variants respect the disabled flag).

## Hard rules
- No Flutter, backend or business-logic changes. No paid resources. Do not touch other agents' PRs.
- Do not invent operations the backend lacks without marking them (see matrix.md).
- Do not shrink text or hide important actions to fit more; no filler on tablets.
- A check that was not run or could not run is reported as not passed, with the blocker.
- One owner per page: a stream edits only its own V3.1 page. Shared components and variables belong to the
  Design System stream; others ask through their report.

## Accessibility and adaptivity targets (key scenarios)
320x568, 360x800, 390x844, 412x915, tablet portrait and landscape; Control 768/1024/1280/1440/1920; text 100/150/200%;
light and dark; RU/KK/EN with long strings; contrast AA (check orange accents on small text); touch targets >= 48;
Control keyboard order and focus states; VoiceOver/TalkBack semantics documented per component.

## Added by the owner on 2026-12-30
- Effort goes to V3.1 only; the V3 click run is closed. V3 stays unchanged.
- Full interactive run of V3.1 in Figma Presentation, not only scripted link checks; then fix and regression-check.
- Changes to shared components must not introduce new defects: components are frozen during page fixes; any later
  change is followed by regression on all four pages.
- Do not declare V3.1 ready without confirmed checks. No Flutter transfer before final acceptance.
