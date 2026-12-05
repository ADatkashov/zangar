# User flows and navigation (based on designed screens; Future steps marked)

## Client — create a booking (supported path)
```mermaid
flowchart LR
  H[HS-001 Главная] --> C[HS-002 Категории]
  C --> S[HS-003 Подкатегории]
  S --> R[HS-004 Результаты]
  H --> Q[HS-005 Поиск] --> R
  R --> F[HS-006 Фильтры] --> R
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
  confirmed --> completed: FUTURE (no contract) HS-018
```
Screens: HS-017 active orders list, HS-019 pending, HS-020 confirmed, HS-021 declined (recovery = new request with another time), HS-023 history. 409 invalid_state on cancel needs an error state (not designed).

## Client — navigation
Bottom tabs: Главная, Каталог, Заказы, Профиль (HS-001, 017, 025). Profile → HS-023 История, HS-026 Адреса (Future), HS-027 Уведомления (Future), HS-028 Поддержка (Future). Language/Theme/Security rows have no designed screen yet. Back arrows only on non-root screens.

## Pro
Tabs: Заявки (PRO-001) · Услуги (PRO-003) · Профиль (not designed). Requests: confirm / decline (decline needs a confirmation sheet — not designed). Services: Добавить услугу → PRO-004 → publish (201) or invalid_hours (422); deactivate is final in the contract.

## Business
Tabs: Обзор (BIZ-001) · Заявки · Услуги · Профиль. Заявки/Услуги reuse the Pro screens. Team, schedule, finance are Future.

## Control
Sidebar: Партнёры → CTRL-001 (createPartner; 201 / 409 already_linked). Everything else Future.

## Gaps in flows (not designed)
Onboarding/sign-in (exists in the Flutter app, out of this scope), empty states, offline, session-expired, KK/EN variants, decline confirmation (Pro), cancel 409, success state of CTRL-001, all future-scope flows (master selection, tracking, estimate/extra work/price approval, reviews, disputes, payment, reschedule, replacement).
