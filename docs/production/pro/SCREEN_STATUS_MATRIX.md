# ZANGAR Pro - screen status matrix (actual readiness)

Single writer for the programme started 2026-12-21. Statuses from `design/home-services/pro/IMPLEMENTATION_STATUS.md` and `design/verification/pro/MATRIX.md` were **not** trusted: each screen is re-audited in order and only raised with evidence recorded here.

Ladder: NOT_STARTED -> AUDITED -> IN_PROGRESS -> VISUAL_VERIFIED -> TESTED -> DEV_VERIFIED -> READY_FOR_OWNER_REVIEW -> ACCEPTED -> PRODUCTION_READY. DEV is not PROD.

| # | Screen | Status | Visual evidence | Tests | PR | DEV | Notes |
|---|---|---|---|---|---|---|---|
| 1 | Splash Screen | VISUAL_VERIFIED | `design/verification/pro/screen-01-splash/` (before, after light/dark, overlay; headless render, 4 rounds; not a device capture) | `test/splash_test.dart` (9), full Pro suite 70 passed / 27 skipped, analyze clean | #742 (section A) | - | No backend. Ribbon mark redrawn, layout and ground to reference, dark wordmark fixed. Kept: Manrope wordmark, quiet progress ring |
| 2 | Вход по номеру телефона | VISUAL_VERIFIED | `design/verification/pro/screen-02-phone-signin/` (before/after light+dark, overlay; headless, 4 rounds) | Pro 70 passed / 27 skipped, analyze clean; phone_signin package 23 passed | #742 (section A) | - | No backend. Shared package: additive `submitGap`. Kept: pale disabled button until a valid number, shared field flag/placeholder |
| 3 | Подтверждение шестизначного SMS-кода | VISUAL_VERIFIED | `design/verification/pro/screen-03-otp/` (before/after light+dark, overlay; headless, 3 rounds) | `test/otp_page_test.dart` (3); Pro 77 passed / 27 skipped, analyze clean; phone_signin 23 passed | #742 (section A) | - | No backend. Own OTP page; 6 cells from server challenge (reference 4 = mock). Navigation: Back -> phone form |
| 4 | Регистрация профиля мастера | NOT_APPLICABLE | - | - | - | - | No reference image and no screen: the account is created by Keycloak at first sign-in (IMPLEMENTATION_STATUS row 4); the first-run state is screens 5/7. Recorded, not invented |
| 5 | Ожидание подключения к компании | VISUAL_VERIFIED | `design/verification/pro/screen-05-waiting/` (3 rounds, light+dark) | `test/account_pages_test.dart` (7), full Pro suite 84 passed / 27 skipped, analyze clean | #742 (section A) | - | No backend change. Full-screen account page; pictogram instead of the mock's raster artwork; real invite-accept button kept |
| 6 | Мастер успешно подключён к компании | VISUAL_VERIFIED | `design/verification/pro/screen-06-linked/` (2 rounds, light; dark by layout test) | `test/account_pages_test.dart` (8), Pro suite 85 passed / 27 skipped, analyze clean | #742 (section A) | - | No backend. Full-screen success page; verified-company row omitted (no API field) |
| 7 | Аккаунт не привязан к компании | MERGED_INTO_5 | `design/verification/pro/screen-05-waiting/COMPARISON.md` | - | #742 | - | Same backend state (403 `not_a_specialist`) as screen 5; API cannot distinguish them; one page implemented, deviation recorded |
| 8 | Доступ к аккаунту ограничен | VISUAL_VERIFIED | `design/verification/pro/screen-08-restricted/` (2 rounds, light+dark) | `account_pages_test`, `workspace_test` restricted flow | #742 | - | Moved to shared `ProAccountPage`; retry link kept (real function) |
| 9 | Мастер деактивирован компанией | VISUAL_VERIFIED | `design/verification/pro/screen-09-deactivated/` (2 rounds, light+dark) | `account_pages_test`, `workspace_test` | #742 | - | Full-screen page, stacked lockup; pictogram illustration |
| 10 | Dashboard мастера | VISUAL_VERIFIED | `design/verification/pro/screen-10-dashboard/` (2 rounds, light/dark; headless render, not a device capture) | `workspace_test.dart` dashboard flow (new-order banner needs unread feed), Pro suite 85 passed / 27 skipped, analyze clean | section B PR | - | Quiet ref-10 card by default; ref-14 banner/card only with an assigned order + unread notification. Kept deviations: no photo API (silhouette), real address/slot instead of mock text, subtitle wraps to 2 lines |
| 11 | Сводка заказов за сегодня | MERGED_INTO_10 | `design/verification/pro/screen-10-dashboard/` | - | section B PR | - | Reference 11 is a second Home header variant ("Заказы сегодня", date, status dropdown, today's list). AGENTS.md: the first variant wins (ref 10). The 3 counters are verified in screen 10; the today list is covered by Orders/Schedule ("Смотреть все"). Kept deviation recorded here |
| 12 | Переключение статуса доступности | VISUAL_VERIFIED | `design/verification/pro/screen-12-availability/` (2 rounds, light/dark; headless render) | `workspace_test.dart` availability flow, Pro suite 85 passed / 27 skipped, analyze clean | section B PR | - | PUT /pro/availability; local until Сохранить. Minor: no wave bg |
| 13 | Мастер недоступен для новых заказов | VISUAL_VERIFIED | `design/verification/pro/screen-13-unavailable/` (2 rounds, light/dark; headless render) | `workspace_test.dart` (dashboard-unavailable page, become-available), Pro suite 85 passed | section B PR | - | Whole Home becomes the state page; orders stay on Orders/Schedule tabs |
| 14 | Новый назначенный заказ — уведомление | VISUAL_VERIFIED | `design/verification/pro/screen-14-new-order/` (2 rounds, light/dark; headless render) | `workspace_test.dart` dashboard (banner needs unread feed), Pro suite 85 passed | section B PR | - | Banner + detailed card when assigned order + unread notification; counters hidden in that state. Kept: first Home header variant, no description/duration fields |
| 15 | Центр уведомлений | VISUAL_VERIFIED | `design/verification/pro/screen-15-notifications/` (2 rounds, light/dark; headless render) | `shell_test.dart` notifications, Pro suite 85 passed | section B PR | - | Chips fit at 450 dp; Back arrow kept instead of ⋮ (no menu contents defined) |
| 16 | Все заказы | VISUAL_VERIFIED | `design/verification/pro/screen-16-all-orders/` (2 rounds, light only; headless render) | Pro suite 85 passed, analyze clean | section C PR | - | Title per segment, smaller card type; first header variant kept |
| 17 | Новые назначенные заказы | VISUAL_VERIFIED | `design/verification/pro/screen-17-new-orders/` (2 rounds, light/dark; headless render) | Pro suite 85 passed, analyze clean | section C PR | - | Kept: search row, no category line (no API field) |
| 18 | Активные заказы | VISUAL_VERIFIED | `design/verification/pro/screen-18-active-orders/` (light/dark; headless render) | Pro suite 85 passed, analyze clean | section C PR | - | Title per segment; no Back on tab root (navigation rule) |
| 19 | История заказов | VISUAL_VERIFIED | `design/verification/pro/screen-19-order-history/` (light/dark; headless render) | Pro suite 85 passed, analyze clean | section C PR | - | Price omitted (no earnings in MVP) |
| 20 | Фильтрация заказов | VISUAL_VERIFIED | `design/verification/pro/screen-20-order-filter/` (2 rounds, light; headless render) | Pro suite 85 passed, analyze clean | section C PR | - | Absent by contract: service type, custom period, distance sort |
| 21 | Детали нового заказа | DESIGN_LOCAL_VERIFIED | `design/verification/pro/screen-21-new-order-details/` (1 round re-audit, no change; headless render) | - | section C PR | - | Not raised to VISUAL_VERIFIED: only one compare round. No chat/category (no API) |
| 22 | Подтверждение назначения | DESIGN_LOCAL_VERIFIED | `design/verification/pro/screen-22-accept-confirmation/` (1 round re-audit, no change; headless render) | - | section C PR | - | Price row omitted (no earnings in MVP); one round only |
| 23 | Отказ от назначения | DESIGN_LOCAL_VERIFIED | `design/verification/pro/screen-23-decline/` (1 round re-audit, no change; headless render) | - | section C PR | - | Reason required before enabling; one round only |
| 24 | Детали активного заказа | DESIGN_LOCAL_VERIFIED | `design/verification/pro/screen-24-active-order-details/` (1 round re-audit, no change; headless render) | - | section D PR | - | Consumer name/phone hidden by rule; no materials/chat/slot-duration data; one round only |
| 25 | Отменённый заказ | DESIGN_LOCAL_VERIFIED | `design/verification/pro/screen-25-cancelled-order/` (1 round re-audit, no change; headless render) | - | section D PR | - | Deltas listed in COMPARISON.md; one round only |
| 26 | Адрес клиента на карте | DESIGN_LOCAL_VERIFIED | `design/verification/pro/screen-26-client-address-map/` (1 round re-audit, no change; headless render) | - | section D PR | - | Deltas listed in COMPARISON.md; one round only |
| 27 | Маршрут до клиента | MERGED_INTO_26 | `design/verification/pro/screen-27-route-to-client/COMPARISON.md` | - | section D PR | - | Same JobMapScreen as 26; refs 26 and 27 are two layouts of one screen, first variant (26: summary, map, address, client, comment, CTA) wins per AGENTS.md; ref-27 combined card kept as recorded deviation |
| 28 | Подтверждение выезда | DESIGN_LOCAL_VERIFIED | `design/verification/pro/screen-28-confirm-departure/` (1 round re-audit, no change; headless render) | - | section D PR | - | Deltas listed in COMPARISON.md; one round only |
| 29 | Статус «В пути» | DESIGN_LOCAL_VERIFIED | `design/verification/pro/screen-29-en-route/` (1 round re-audit, no change; headless render) | - | section D PR | - | Deltas listed in COMPARISON.md; one round only |
| 30 | Подтверждение прибытия | DESIGN_LOCAL_VERIFIED | `design/verification/pro/screen-30-confirm-arrival/` (1 round re-audit, no change; headless render) | - | section D PR | - | Deltas listed in COMPARISON.md; one round only |
| 31 | Статус «На месте» | DESIGN_LOCAL_VERIFIED | `design/verification/pro/screen-31-arrived/` (1 round re-audit, no change; headless render) | - | section D PR | - | Deltas listed in COMPARISON.md; one round only |
| 32 | Начало выполнения работ | DESIGN_LOCAL_VERIFIED | `design/verification/pro/screen-32-start-work/` (1 round re-audit, no change; headless render) | - | section D PR | - | Deltas listed in COMPARISON.md; one round only |
| 33 | Статус «В работе» | DESIGN_LOCAL_VERIFIED | `design/verification/pro/screen-33-in-progress/` (1 round re-audit, no change; headless render) | - | section D PR | - | Deltas listed in COMPARISON.md; one round only |
| 34 | Информация о клиенте и связь с ним | DESIGN_LOCAL_VERIFIED | `design/verification/pro/screen-34-client-info/` (1 round re-audit, no change; headless render) | - | section D PR | - | Deltas listed in COMPARISON.md; one round only |
| 35 | Возникла проблема при выполнении заказа | DESIGN_LOCAL_VERIFIED | `design/verification/pro/screen-35-report-problem/` (2 rounds; densified, still below fold in capture; headless render) | Pro suite 85 passed | section E PR | - | Deltas in COMPARISON.md |
| 36 | Запрос переноса даты и времени | DESIGN_LOCAL_VERIFIED | `design/verification/pro/screen-36-reschedule-request/` (1 round re-audit, no change; headless render) | Pro suite 85 passed | section E PR | - | Deltas in COMPARISON.md |
| 37 | Результат рассмотрения запроса на перенос | BLOCKED_BY_BACKEND | `design/verification/pro/screen-37-reschedule-result/` (gap analysis) | - | - | - | No structured reschedule decision/approved slot in API; needs backend PR, then Flutter result screen |
| 38 | Создание сметы | DESIGN_LOCAL_VERIFIED | `design/verification/pro/screen-38-estimate-create/` (1 round re-audit, no change; headless render) | - | section F PR | - | Deltas in COMPARISON.md; one round only |
| 39 | Добавление позиции в смету | DESIGN_LOCAL_VERIFIED | `design/verification/pro/screen-39-estimate-add-line/` (1 round re-audit, no change; headless render) | - | section F PR | - | Deltas in COMPARISON.md; one round only |
| 40 | Редактирование позиции сметы | DESIGN_LOCAL_VERIFIED | `design/verification/pro/screen-40-estimate-edit-line/` (1 round re-audit, no change; headless render) | - | section F PR | - | Deltas in COMPARISON.md; one round only |
| 41 | Предварительный просмотр сметы | DESIGN_LOCAL_VERIFIED | `design/verification/pro/screen-41-estimate-preview/` (1 round re-audit, no change; headless render) | - | section F PR | - | Deltas in COMPARISON.md; one round only |
| 42 | Отправка сметы клиенту | AUDITED | - | - | - | - | No capture yet (send action lives in the estimate editor/preview); not reviewed this pass |
| 43 | Ожидание согласования сметы | DESIGN_LOCAL_VERIFIED | `design/verification/pro/screen-43-estimate-waiting/` (2 rounds; new EstimateDetailScreen; headless render) | Pro suite 87 passed, analyze clean | section F PR | - | Number/timeline/reason/client comment absent: not in API |
| 44 | Смета согласована | DESIGN_LOCAL_VERIFIED | `design/verification/pro/screen-44-estimate-approved/` (2 rounds; new EstimateDetailScreen; headless render) | Pro suite 87 passed, analyze clean | section F PR | - | Number/timeline/reason/client comment absent: not in API |
| 45 | Смета отклонена — редактирование | DESIGN_LOCAL_VERIFIED | `design/verification/pro/screen-45-estimate-rejected/` (2 rounds; new EstimateDetailScreen; headless render) | Pro suite 87 passed, analyze clean | section F PR | - | Number/timeline/reason/client comment absent: not in API |
| 46 | Фото до начала работ | DESIGN_LOCAL_VERIFIED | `design/verification/pro/screen-46-photos-before/` (2 rounds; headless) | Pro suite 87 passed, analyze clean | section G PR | - | No order photo/counter/dashed border: not in API/contract |
| 47 | Камера — фотографирование результата | NOT_APPLICABLE | OS camera UI via image_picker, outside the app | - | - | - | Native system screen; app side is the Камера/Сделать фото button (46) |
| 48 | Выбор фотографий из галереи | NOT_APPLICABLE | OS gallery picker via image_picker, outside the app | - | - | - | Native system screen; app side is the Галерея button (46) |
| 49 | Предварительный просмотр фотографии | AUDITED | `design/verification/pro/screen-49-photos/` (round 1 audit) | - | - | - | GAP major: no thumbnail strip/arrows/caption |
| 50 | Загрузка фотографий | AUDITED | `design/verification/pro/screen-50-photos/` (round 1 audit) | - | - | - | GAP major: no dedicated queue screen, file names/sizes/ETA |
| 51 | Ошибка загрузки фотографии | AUDITED | `design/verification/pro/screen-51-photos/` (round 1 audit) | - | - | - | GAP major: error is inline, not a modal over the queue |
| 52 | Фото после выполнения работ | AUDITED | `design/verification/pro/screen-52-photos/` (round 1 audit) | - | - | - | GAP major: no thumbnail grid / report button variant |
| 53 | Итоговый отчёт о выполненной работе | AUDITED | `design/verification/pro/screen-53-completion-report/` (round 1 audit, structure matches) | - | - | - | Minor deviations only; second round pending |
| 54 | Подтверждение завершения заказа | AUDITED | `design/verification/pro/screen-54-completion-confirm/` (round 1 audit, structure matches) | - | - | - | Minor deviations only; second round pending |
| 55 | Заказ успешно завершён | AUDITED | `design/verification/pro/screen-55-completion-success/` (round 1 audit, structure matches) | - | - | - | Minor deviations only; second round pending |
| 56 | Календарь заказов | AUDITED | `design/verification/pro/screen-56-schedule-month/` (round 1 audit) | - | - | - | nav order/brand header differ; legend unavailable not in API |
| 57 | Расписание на день | AUDITED | `design/verification/pro/screen-57-schedule-day/` (round 1 audit) | - | - | - | no breaks in API; badge truncation at 369dp to fix |
| 58 | Расписание на неделю | AUDITED | `design/verification/pro/screen-58-schedule-week/` (round 1 audit) | - | - | - | same header/nav deviations as 56 |
| 59 | Мой рабочий график | AUDITED | `design/verification/pro/screen-59-company-schedule/` (round 1 audit) | - | - | - | GAP major: no dedicated screen, no breaks |
| 60 | Управление доступностью | AUDITED | `design/verification/pro/screen-60-availability/` (round 1 audit) | - | - | - | GAP major: only the toggle is backed by the API |
| 61 | Отзывы клиентов | AUDITED | `design/verification/pro/screen-61-reviews/` (round 1 audit) | - | - | - | client identity hidden by rule; no reviewer avatar |
| 62 | Детали отзыва | AUDITED | `design/verification/pro/screen-62-review-details/` (round 1 audit) | - | - | - | no reply/contact (no API), no photos |
| 63 | Рейтинг мастера | AUDITED | `design/verification/pro/screen-63-rating/` (round 1 audit) | - | - | - | not reviewed; no capture |
| 64 | Список споров по моим заказам | AUDITED | `design/verification/pro/screen-64-disputes/` (round 1 audit) | - | - | - | subtitle absent; second round pending |
| 65 | Детали спора | AUDITED | `design/verification/pro/screen-65-dispute-details/` (round 1 audit) | - | - | - | no participants, materials or support actions in the API |
| 66 | Профиль мастера | AUDITED | - | - | - | - | Carried over: DESIGN_VERIFIED |
| 67 | Редактирование личных данных | AUDITED | - | - | - | - | Carried over: DESIGN_LOCAL_VERIFIED |
| 68 | Информация о компании | AUDITED | - | - | - | - | Carried over: DESIGN_LOCAL_VERIFIED |
| 69 | Моя специализация | AUDITED | - | - | - | - | Carried over: DESIGN_LOCAL_VERIFIED |
| 70 | Настройки приложения | AUDITED | - | - | - | - | Carried over: DESIGN_IN_PROGRESS |
| 71 | Выбор языка | AUDITED | - | - | - | - | Carried over: DESIGN_IN_PROGRESS |
| 72 | Выбор темы | AUDITED | - | - | - | - | Carried over: DESIGN_IN_PROGRESS |
| 73 | Безопасность аккаунта | AUDITED | - | - | - | - | Carried over: DESIGN_LOCAL_VERIFIED |
| 74 | Управление Passkey | AUDITED | - | - | - | - | Carried over: DESIGN_IN_PROGRESS |
| 75 | Активные устройства | AUDITED | - | - | - | - | Carried over: DESIGN_IN_PROGRESS |
| 76 | Помощь и поддержка | AUDITED | - | - | - | - | Carried over: DESIGN_LOCAL_VERIFIED |
| 77 | Создание обращения | AUDITED | - | - | - | - | Carried over: DESIGN_LOCAL_VERIFIED |
| 78 | Мои обращения | AUDITED | - | - | - | - | Carried over: DESIGN_LOCAL_VERIFIED |
| 79 | Детали обращения | AUDITED | - | - | - | - | Carried over: DESIGN_LOCAL_VERIFIED |
| 80 | Подтверждение выхода из аккаунта | AUDITED | - | - | - | - | Carried over: DESIGN_LOCAL_VERIFIED |
| 81 | Нет назначенных заказов | AUDITED | - | - | - | - | Carried over: DESIGN_LOCAL_VERIFIED |
| 82 | Нет активных заказов | AUDITED | - | - | - | - | Carried over: DESIGN_LOCAL_VERIFIED |
| 83 | История заказов пуста | AUDITED | - | - | - | - | Carried over: DESIGN_LOCAL_VERIFIED |
| 84 | Нет уведомлений | AUDITED | - | - | - | - | Carried over: IMPLEMENTED (no visual evidence recorded) |
| 85 | Нет отзывов | AUDITED | - | - | - | - | Carried over: DESIGN_LOCAL_VERIFIED |
| 86 | Нет подключения к интернету | AUDITED | - | - | - | - | Carried over: DESIGN_LOCAL_VERIFIED |
| 87 | Ошибка сервера | AUDITED | - | - | - | - | Carried over: DESIGN_LOCAL_VERIFIED |
| 88 | Skeleton UI | AUDITED | - | - | - | - | Carried over: DESIGN_LOCAL_VERIFIED |
