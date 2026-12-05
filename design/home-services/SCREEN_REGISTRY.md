# Screen registry (generation log)
The rows retain the status of each PNG at export. For current backend and application availability, see [the capability matrix](BACKEND_CAPABILITY_MATRIX.md).

Project ID for all rows: 1020489410004847614. Review: reviewed = PNG inspected visually, defects listed in design-review/REVIEW.md. HTML is retrievable in Stitch by the listed file name (not stored in Git yet: the MCP returns HTML inline, too large to save without a shell path).

| ID | Screen | Concept | Stitch screen ID | Generation | Export | Review | Artifact |
|---|---|---|---|---|---|---|---|
| C-A1 | Client Home | A | bae311a25def486392c3d3f565f26143 | generated | PNG | reviewed | concepts/concept-a/a1-home.png |
| C-B1 | Client Home | B | 0b73aff1b4794e8ba3646944f8b3df8a | generated (4th attempt; earlier attempts timed out; unknown duplicates may exist in Stitch) | PNG | reviewed | concepts/concept-b/b1-home.png |
| C-C1 | Client Home | C | 721ecad0c5544fe89e055138799e934e | generated | PNG | reviewed | concepts/concept-c/c1-home.png |
| HS-002 | Все категории v2 (v1 `964937d2c49b44db99d6b4ae030e8183` superseded: raw icon text) | A (chosen) | e03e644a2ce0413f854dac4cc3f0e9f6 | generated + 1 fix | PNG | reviewed (top 1500 px) | client/light/HS-002-categories.png |
| HS-007 | Детальная страница услуги v2 (v1 `e5f49d28d2864f36b643526ff9108d7f` superseded) | A | 2cb8c9c5df594d619c91299eccb4df05 | generated + 1 fix iteration | PNG (Stitch screenshot cut at 1768 px: warranty/reviews not visible) | reviewed, open items | client/light/HS-007-service-detail.png |
| HS-014 | Проверка заявки v2 (v1 `b49d236e8e60474287b880f509e0b696` superseded) | A | 3fc613e72b9647f28dd14519b8b8b329 | generated + 1 fix iteration | PNG | reviewed | client/light/HS-014-review-order.png |
| HS-015 | Не удалось отправить заявку (error state of step 4) | A | fe2f9f3943e84aeab921002237e3ef98 | generated | PNG | reviewed (minor defects open) | client/light/HS-015-submit-error.png |
| HS-018 | Детали заказа: Выполнен — FUTURE / Backend Required (no `completed` status) | A | 552bbf3890114e59ab678b67be40fb86 | generated | PNG | reviewed (defects open) | client/future/HS-018-order-completed-FUTURE.png |
| HS-023 | История заказов | A | 9a0ff67f7b404a82abee4b02680343ed | generated | PNG | reviewed (minor defects open) | client/light/HS-023-order-history.png |
| HS-024 | Выполненный заказ | A | covered by HS-018 (FUTURE) | merged into HS-018 | PNG | see HS-018 | client/future/HS-018-order-completed-FUTURE.png |
| HS-001 | Главная (copy of concept screen C-A1) | A | bae311a25def486392c3d3f565f26143 | generated (concept) | PNG | reviewed in concept comparison | client/light/HS-001-home.png |
| HS-026 | Сохранённые адреса — FUTURE / Backend Required | A | fffe1ac3844548fea975c167a6e3fc6c | generated | PNG | reviewed (minor defects open) | client/future/HS-026-saved-addresses-FUTURE.png |
| HS-027 | Уведомления — FUTURE / Backend Required | A | 7d3904959f544cabbbfa07c1abefadc0 | generated | PNG | reviewed (minor defects open) | client/future/HS-027-notifications-FUTURE.png |
| HS-028 | Поддержка — FUTURE / Backend Required | A | 6056ae1b26fa473fb6e689c026d239d2 (v1 b7a2200f… was all-serif) | generated + 1 fix | PNG | reviewed (minor defects open) | client/future/HS-028-support-FUTURE.png |
| HS-019D | Заказ №4823 — DARK (v2 design system) | A-dark | 07ec7063eaf54bb8afaab71cf6d1d9e4 (first attempt `7ffe1092…` used Concept C by mistake: design system was not yet applied; ignore it) | generated | PNG | reviewed (minor defects open) | client/dark/HS-019-order-pending-dark.png |
| HS-001D | Главная — DARK | A-dark | 87f1ae20fb8245fdbfeec154d4d1dad8 | generated | PNG | reviewed (defects open) | client/dark/HS-001-home-dark.png |
| HS-004D | Результаты: список услуг «Сантехника» — DARK (equivalent of light HS-004, without sort/filter) | A-dark | bc8c749fb9984af1a1eee3aa46984cc4 | generated | PNG | reviewed (minor defects open) | client/dark/HS-004-service-list-dark.png |
| HS-014D | Проверка заявки — DARK | A-dark | 01d2209729a8453996dd8ba58c19560a | generated | PNG | reviewed (minor defects open) | client/dark/HS-014-review-order-dark.png |
| HS-017D | Заказы: Активные — DARK v2 (v1 `9997109b40c64cc6bfc683ddc1a088af` superseded: stray header, grey nav pill) | A-dark | 1cb286524fe046bab986f6aced40420d | generated + 1 fix iteration | PNG | reviewed (minor defects open) | client/dark/HS-017-orders-active-dark.png |
| HS-012/013 | Дата и время | A | c6d53d4495c94047873bd9513f1d6cd4 | generated | PNG (primary button cut at bottom of Stitch screenshot) | reviewed | client/light/HS-012-013-date-time.png |
| HS-008 | Описание задачи (шаг 1 из 4) | A | 0f356f78b67d42e0ac0c5c207bbdea45 | generated | PNG | reviewed | client/light/HS-008-describe-task.png |
| HS-010 | Адрес (шаг 2 из 4; карта и сохранённые адреса помечены «Скоро») | A | c440ec85651f4d67967a012e0b6e6330 | generated | PNG | reviewed | client/light/HS-010-address.png |
| HS-017 | Заказы: Активные (вкладка «История» = HS-023, Future: no `completed` status) | A | a8afde1935374ae9bc52602253c35f18 | generated | PNG | reviewed | client/light/HS-017-orders-active.png |
| HS-022 | Отмена заказа (bottom sheet) | A | 828ebdf71b1c40daab3e2ea587d716da | generated | PNG | reviewed | client/light/HS-022-cancel-order.png |
| HS-019 | Заказ №4823 — ожидает подтверждения | A | 527a0642f56e496b9b29d2b8826b2352 | generated | PNG | reviewed (defects open) | client/light/HS-019-order-pending.png |
| HS-003 | Подкатегории: Электрика | A | 97ffb462b02543a3bfed8fb12e0144a8 (v1 d39eb04d… had serif title + search icon) | generated, fixed once | PNG | reviewed (defects open) | client/light/HS-003-subcategories-electric.png |
| HS-005 | Поиск услуг | A | 93276778407e4ba0986a2ac5d294eb6c | generated | PNG | reviewed (minor defects open) | client/light/HS-005-search.png |
| HS-006 | Фильтры и сортировка (bottom sheet) | A | bb4a4a40b19b4b4db0f5f2c0dc607a44 | generated | PNG | reviewed (minor defects open) | client/light/HS-006-filters-sort.png |
| HS-004 | Результаты: Сантехника | A | 112b39caf26d4e0d946c25fa1043529a (v1 f54f2bb5… had wrong icons + truncation) | generated, fixed once | PNG | reviewed (minor defects open) | client/light/HS-004-results-plumbing.png |
| HS-009 | Фото задачи — FUTURE / Backend Required | A | d80de6d3da6d4e0a816f554f38f81816 | generated | PNG | reviewed (minor defects open) | client/future/HS-009-task-photos-FUTURE.png |
| HS-011 | Адрес на карте — FUTURE / Backend Required | A | 681eb335e28d4533b2d61e87ab7f4448 | generated | PNG | reviewed (defects open) | client/future/HS-011-map-address-FUTURE.png |
| HS-025 | Профиль | A | f0ca99a7df6240d0b21e3cb20587c4b6 | generated | PNG | reviewed | client/light/HS-025-profile.png |
| HS-016 | Заявка отправлена v2 (v1 `4e744d81...` superseded: serif headline) | A | 9508cea2740447379f72ec7889e28168 | generated + 1 fix | PNG | reviewed (top 1500 px) | client/light/HS-016-request-sent.png |
| HS-020 | Заказ подтверждён v2 (v1 `881a3697...` superseded) | A | 2272b989348d48a3b82ffdb7a635b033 | generated + 1 fix | PNG | reviewed (top 1500 px) | client/light/HS-020-order-confirmed.png |
| HS-021 | Заказ отклонён v2 (v1 `1d7385f4...` superseded) | A | 2ec76f9fd3e84019ba9de59905888ccc | generated + 1 fix | PNG | reviewed (top 1500 px) | client/light/HS-021-order-declined.png |

HS-020/021 v2 ids were mapped from the edit prompts (the 4821 prompt belongs to HS-020, the 4822 prompt to HS-021); the PNG titles (Заказ №4821 confirmed, №4822 declined) match.

Not generated yet: dark mode for Client screens other than HS-019, HS-001, HS-004 and HS-014 and HS-017, the design system board in Stitch, Pro profile, Business beyond BIZ-001, Control lists and success state. (Future-scope screens FUT-01..09, Pro PRO-001..005, BIZ-001 and CTRL-001/002 are generated: see the sections below.)

## ZANGAR Pro (partner app)
| ID | Screen | Concept | Stitch screen ID | Generation | Export | Review | Artifact |
|---|---|---|---|---|---|---|---|
| PRO-001 | Заявки (incoming requests, root tab) | A | 86cadbe5f2ad4282ba2a947eaa160ca8 | generated | PNG (780x2230) | reviewed (defects open) | pro/PRO-001-requests.png |
| PRO-003 | Мои услуги (partner services, root tab) | A | 6f7489c5b6b048e0be6774583c2b9b92 | generated | PNG (780x1950) | reviewed (minor defects open) | pro/PRO-003-services.png |
| PRO-004 | Новая услуга (create service form) | A | 4bfb4a289a95420b82d6a6edfe5c2134 | generated | PNG (780x2424) | reviewed (defects open) | pro/PRO-004-new-service.png |
| PRO-005 | Отклонить заявку (decline confirmation bottom sheet) | A | 15183821f5fa411fa5656927919b6a12 | generated | PNG | reviewed (minor defects open) | pro/PRO-005-decline-sheet.png |
| PRO-002 | Заявка (partner request detail, confirm/decline) | A | 5870448ee3d644b9a3e5ef38d6282450 | generated | PNG | reviewed (minor defects open) | pro/PRO-002-request-detail.png |

Pro contract (openapi): listPartnerBookingRequests, confirmBookingRequest, declineBookingRequest, listPartnerServices, createPartnerService, deactivatePartnerService = Supported. Generated for Pro: PRO-001 requests, PRO-002 request detail, PRO-003 services, PRO-004 new service, PRO-005 decline sheet. Not generated yet for Pro: deactivate confirmation, profile, empty/error states, dark.

## ZANGAR Control (internal operations console, desktop)
| ID | Screen | Concept | Stitch screen ID | Generation | Export | Review | Artifact |
|---|---|---|---|---|---|---|---|
| CTRL-001 | Подключение партнёра (createPartner form with already_linked error) | A | 8166eea386d64ae58e20d8218da47df2 | generated (DESKTOP 2560x2048) | PNG | reviewed (defects open) | control/CTRL-001-create-partner.png |
| CTRL-002 | Доступ запрещён (403 state) v2 (v1 `708015cc8033441eb21f8a8ca9d7f4a3` superseded: English sidebar items) | A | 6273e6703ed843b89a4b521fe76dfe0f | generated + 1 fix iteration | PNG (2560x2048) | reviewed (minor defects open) | control/CTRL-002-access-denied.png |

Control had only `createPartner` when these PNGs were exported. The current API also includes specialist linking, booking audit, and open dispute management.

## ZANGAR Business (organisation app)
| ID | Screen | Concept | Stitch screen ID | Generation | Export | Review | Artifact |
|---|---|---|---|---|---|---|---|
| BIZ-001 | Обзор (request counts + active services real; team, schedule, finance = Future) | A | c963a6088c964705a599f6559ccd7b48 | generated | PNG (780x2716) | reviewed (minor defects open) | business/BIZ-001-overview.png |

Business has no own contract. The request count derives client-side from `listPartnerBookingRequests`; an ACTIVE-service count cannot come from `listPartnerServices` (it returns deactivated offers too and `Service` has no active flag): mark it Future/Backend Required until an active flag or active-only endpoint exists (the business user is linked to a partner by `createPartner.memberSubject`). The current API includes team reads and master assignment. Schedule, finance and payouts still require backend work.

## Future-scope Client screens (all FUTURE / Backend Required; stored in client/future/)
| ID | Screen | Stitch screen ID | Export | Review | Artifact |
|---|---|---|---|---|---|
| FUT-01 | Выбор мастера | de0061f33ec842acad090f0a4badb79d | PNG | reviewed (minor defects open) | client/future/FUT-01-master-selection-FUTURE.png |
| FUT-02 | Мастер в пути (tracking/ETA) | d9bd17332d1141a8b610e76fa8f335c8 (v1 f58096aa… embedded a fake master name/photo and real-looking map: superseded; also a stray image asset screen `435b9615…` exists in the project) | PNG | reviewed (DEFECT: map image broken) | client/future/FUT-02-tracking-eta-FUTURE.png |
| FUT-03 | Оценка заказа (reviews/rating) | d2b389cb95b24800b9dada8776bff535 | PNG | reviewed (minor defects open) | client/future/FUT-03-review-rating-FUTURE.png |
| FUT-04 | Перенести заказ (reschedule) | f9d31820dd984910b050fdd30639d189 | PNG | reviewed (minor defects open) | client/future/FUT-04-reschedule-FUTURE.png |
| FUT-05 | Смета, доп. работы и согласование цены (one combined screen) | 93c0945fd8044b01b18c4fb7610d43ca | PNG | reviewed (defects open) | client/future/FUT-05-estimate-price-approval-FUTURE.png |
| FUT-06 | Сообщить о проблеме (dispute) | dccf57429e3245558f8b7bf1c66bd80d | PNG | reviewed (minor defects open) | client/future/FUT-06-dispute-FUTURE.png |
| FUT-07 | Оплата (payment, Future/Backend Required) | e856866e8937480aacef8fc3c85048c2 | PNG | reviewed (minor defects open) | client/future/FUT-07-payment-FUTURE.png |
| FUT-08 | Фото до и после (before/after photos, Future/Backend Required) | 4de6c74f90284d75a5f222ba93879c31 | PNG | reviewed (minor defects open) | client/future/FUT-08-before-after-photos-FUTURE.png |
| FUT-09 | Замена мастера (master replacement, Future/Backend Required) | fdee044187654cdcb3d45dfa456c870b | PNG | reviewed (minor defects open) | client/future/FUT-09-master-replacement-FUTURE.png |
All planned future-scope Client screens are generated (estimate, extra work and price approval are combined in FUT-05).
