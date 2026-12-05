# User flows and navigation (based on designed screens; Future steps marked)

## Client — create a booking (supported path)
```mermaid
flowchart LR
  %% Categories, subcategories, search and filters are Future/Backend Required (see matrix). Supported path today: Home -> service list (listServices) -> service detail.
  H[HS-001 Главная] -.Future.-> C[HS-002 Категории]
  H --> D
  Z[Список услуг: listServices] --> D
  H --> Z
  C --> S[HS-003 Подкатегории]
  S --> R[HS-004 Результаты]
  H -.Future.-> Q[HS-005 Поиск] --> R
  R -.Future.-> F[HS-006 Фильтры] --> R
  R --> D[HS-007 Услуга]
  D --> T[HS-008 Описание 1/4]
  T -. Future .-> P[HS-009 Фото]
  T --> A[HS-010 Адрес 2/4]
  A -. Future .-> M[HS-011 Карта]
  A --> TM[HS-012/013 Дата и время 3/4]
  TM --> V[HS-014 Проверка 4/4]
  V -->|ok| OK[HS-016 Заявка отправлена]
  V -->|network error| E[HS-015 Ошибка отправки] --> V
```
Steps and contract: listServices/getService (HS-001, 007), listSlots (HS-012/013), createBookingRequest (HS-014 → 016). Draft persistence on HS-015 is a client duty.

## Client — order lifecycle (supported statuses only)
```mermaid
stateDiagram-v2
  [*] --> pending: createBookingRequest
  pending --> confirmed: partner confirm (HS-020)
  pending --> declined: partner decline (HS-021)
  pending --> cancelled: client cancel (HS-022)
  confirmed --> cancelled: client cancel (HS-022)
  confirmed --> assigned: partner assigns
  assigned --> accepted: specialist accepts
  accepted --> en_route: specialist departs
  en_route --> arrived: specialist arrives
  arrived --> in_progress: specialist starts work
  in_progress --> completed: specialist completes (no pending estimate)
```
Screens: HS-017 active orders list, HS-019 pending, HS-020 confirmed, HS-021 declined (recovery = new request with another time), HS-018 completed order and HS-023 history (completed, cancelled and declined orders). 409 invalid_state on cancel needs an error state (not designed).

## Client — navigation
Bottom tabs: Главная, Каталог, Заказы, Профиль (HS-001, 017, 025). Profile → HS-023 История, HS-026 Адреса (Future), HS-027 Уведомления (Future), HS-028 Поддержка (Future). Language/Theme/Security rows have no designed screen yet. Back arrows only on non-root screens.

## Pro
Tabs: Заявки (PRO-001, detail PRO-002) · Услуги (PRO-003, create PRO-004) · Профиль (not designed). Requests: confirm / decline (decline confirmation sheet: PRO-005, generated; open defects in REVIEW round 37). Services: Добавить услугу → PRO-004 → publish (201) or invalid_hours (422); deactivate is final in the contract.

## Business
Tabs: Обзор (BIZ-001) · Заявки · Услуги · Профиль. Заявки/Услуги reuse the Pro screens. Team, schedule, finance are Future.

## Control
Sidebar: Партнёры → CTRL-001 (createPartner; 201 / 409 already_linked); 403 state CTRL-002. The current API also supports reading a booking audit trail, linking a specialist, and listing and deciding open disputes. Control UI is pending at this baseline.

## Gaps in flows (not designed)
Onboarding/sign-in (exists in the Flutter app, out of this scope), empty states, offline, session-expired, KK/EN variants, cancel 409, success state of CTRL-001, remaining implementation and visual-state gaps are tracked in [the current capability matrix](../BACKEND_CAPABILITY_MATRIX.md).
