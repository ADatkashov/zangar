# Design review (running)
Status (2026-12-05): all rounds below are recorded (38 rounds). Reviewed: concepts A/B/C, Client light and Future screens, dark HS-019/001/004/014/017, Pro PRO-001..005, BIZ-001, CTRL-001/002. Still open: dark mode for the other Client screens, Pro profile, Business beyond overview, Control lists, empty/error/offline states, KK/EN, rendered-pixel contrast.

## Defects found and fixed through Stitch iterations
- HS-007 v1: app bar title said "Категории" (wrong context); rating "(128 отзывов)" wrapped; provider text "ZANGAR Home Services, Алматы" is not a master; content cut. FIXED in v2 (title removed, one-line rating, text removed).
- HS-014 v1: web footer "© 2024 ZANGAR Home Services, Almaty" + legal links on a mobile screen; duplicate "Изменить"; redundant "100%". FIXED in v2.
## Open items
- HS-007 v2: Stitch screenshot is cut at 1768 px, so warranty + reviews (requested) are unverified in the PNG; verify in the Stitch canvas/HTML.
- Rating / review count: `Service.master.rating` and `reviews` exist as optional PARTNER-DECLARED fields (show only when non-null, never as verified reviews; see the Correction section). Warranty and "Оплачивается отдельно" have no field and must be removed or labelled Future before implementation; "Что входит" maps to `included[]` (max 12).
- C-A1/C-B1 show an active-order strip with "Мастер в пути / ETA": no tracking in backend (Future Scope).
- C-C1: palette drifted (amber on black instead of brass on petrol), Stitch added an unrequested "Чат" tab and gradient overlays.
- Contrast ratios are NOT yet measured (only visual impression). WCAG report pending.
- RU only so far; KK/EN long-string checks pending.
- Dark mode for the chosen concept not generated.

## Round 2 (HS-002, HS-012/013, HS-016, HS-020, HS-021)
Fixed via Stitch: HS-002 raw icon text in "Мелкий бытовой ремонт" (v2 shows handyman icon); HS-016/020/021 serif headlines replaced by Manrope (consistent with the system).
Open:
- HS-012/013: "75%" duplicates "Шаг 3 из 4"; Stitch screenshot clips the primary button (check in canvas).
- HS-020: "Отменить заказ" is saturated red; use a neutral/danger token from the design system when the tokens are defined.
- HS-021: "Найти другого исполнителя" has no backend contract (replacement) = Future/Backend Required; the supported recovery is "Выбрать другое время" (new request).
- HS-002: category hints text is illustrative; categories must come from a backend that does not exist yet.
- Cancel button in HS-020 is supported (cancelBookingRequest); "Связаться с поддержкой" has no backend/contact policy yet.
- Only the top 1500 px of each 1768 px screen was inspected in round 2.

## Round 3 (HS-008, HS-010, HS-017)
- Booking flow numbering is now consistent: HS-008 step 1, HS-010 step 2, HS-012/013 step 3, HS-014 step 4 of 4 (the earlier HS-014 and HS-012/013 used the same scheme).
- HS-017: a back arrow sits on a bottom-nav root tab (should be none); "Отклонён" badge is saturated red, while HS-021 uses calm neutral: unify through status tokens (Declined = neutral/danger-soft). Status badges do pair icon + text (good for color-blind users).
- HS-008: disabled "Продолжить" is low contrast (acceptable for a disabled control under WCAG, but add helper text on what is missing).
- HS-010: future items are marked "Скоро" so they are not mistaken for implemented features (matches the capability matrix: saved addresses and map pin are Backend Required).

## Round 4 (HS-022)
- Good: restrained dark red for the destructive action (contrast vs white text looks high; ratio not yet measured), neutral secondary, dimmed backdrop keeps context.
- Backend gap: `cancelBookingRequest` has no request body, so the optional reason chips ("Изменились планы" etc.) are NOT supported. Either drop them or mark as Future (analytics reason). Also 409 invalid_state (already declined/cancelled) needs an error state.

## Round 5 (HS-019, HS-025)
- HS-019: good status pill (icon + text), clear timeline, price "от 6 000 ₸ · оплата после выполнения" consistent with no-payment scope. Defects: invented SLA "Партнёр обычно отвечает в течение 30 минут" has no backend support (remove or mark Future); timeline step "Мастер приедет" implies master assignment (Future); "Связаться с поддержкой" has no contact policy (Backend Required); cancel is supported (cancelBookingRequest). Only PNG inspected at 780x1768.
- HS-025: no back arrow on root tab (correct), future items tagged "Скоро" (saved addresses, favourites, notifications, support). "Безопасность" and language/theme are not tagged and have no backend contract; "Выйти" in saturated red should use the danger token. Profile name/phone come from Identity (read-only in this scope).

## Round 6 (HS-003)
- v1 had a serif title and a search icon on a screen without search; fixed via edit (v2 `97ffb462…`).
- Open: v2 title "Электрика" is right-aligned next to the back arrow (inconsistent with other screens, which centre or left-align titles); fix in the design-system app-bar spec. Price hints "от X ₸" are illustrative values: `listServices`/`getService` exist and `Service.priceFrom` is required; the amounts shown are not real data. Only the top 700 px of v2 inspected.

## Round 7 (HS-005)
- Good: sans-serif titles, clear (x) button, price emphasised in indigo, category in grey. First screen with no generation defects needing a fix.
- Open: long name truncated ("Замена розетки или выкл…") — allow two lines (KK/EN strings will be longer); filter icon in the search bar leads to HS-006 (filters/sort), which is not yet designed; "Недавние запросы" displayed together with results is odd (belongs to the empty-query state); search has no backend endpoint (client-side filter of a static catalog or Backend Required); empty-result state ("Ничего не найдено") still to be designed.

## Round 8 (HS-006)
- Good: sans-serif titles, clear radio/chip selected states, sticky action bar with result count, no ratings/verified filters.
- Open: price slider shows one thumb but the label says a range "от 2 000 до 20 000" (needs two thumbs); sheet title "Фильтры и сортировка" is indigo while other titles are dark (token inconsistency); "По популярности" sort has no backend basis (no popularity metric); the blurred background list is unreadable (fine for a modal); catalogue filtering/sorting has no backend endpoint (Backend Required, or client-side on a static catalogue).

## Round 9 (HS-004)
- v1 defects fixed via edit (v2 `112b39ca…`): mismatched icons (4K badge for siphon, restroom icon for toilet, broom for clog) and truncated names/descriptions.
- Open: "Установка унитаза" icon is a shower-like glyph, not a toilet (acceptable placeholder; define the icon set in the design system); sort label "Сначала дешевле" and filters are not supported: `listServices` exposes no server-side sorting or filtering (Backend Required, not a missing endpoint); the bar title is centred here but right-aligned in HS-003 (unify in the app-bar spec).

## Round 10 (HS-009, FUTURE)
- Photo upload is not in the backend contract (no attachments endpoint): the screen is stored under `client/future/` and carries a "Скоро" pill plus an info card "Загрузка фото появится в следующих версиях", so it cannot be mistaken for a shipped feature. In the MVP flow the step is skipped (HS-008 → HS-010).
- Open: the sample thumbnail is a stock-style interior photo (placeholder content; replace with a neutral grey placeholder in the final kit); the grid shows 4 tiles while the helper says "До 5 фото"; "Продолжить" is fully active although the feature is unavailable (should be disabled or route-skipped in the future-state spec); the info card is placed above the grid, good for visibility.

## Round 11 (HS-011, FUTURE)
- Map pin and geocoding are not in the backend contract; screen lives in `client/future/` with a "Скоро" pill and an info chip.
- Defects (open): the map is a low-resolution raster with English street labels ("Central Park", "Al-Farabi Ave") that looks like a third-party map tile — it is a Stitch-generated visual reference only; the real map provider and its licence/attribution must be decided by the owner (not in this design scope) and this image must not be reused as an asset. A stray clipped glyph "A)" is visible at the left edge under the top bar; map block has hard frame edges instead of full-bleed; "Подтвердить адрес" is active although the pin cannot be moved; the address "Самал-2, 58" is prefilled (illustrative data).
- Title colour is indigo here vs dark on other screens (token inconsistency to resolve in the design system).

## Round 12 (HS-015)
- HS-015 is defined here as the error state of the booking submit step (network/server failure); success is HS-016, review is HS-014.
- Good: calm amber banner instead of saturated red, icon + text (not colour alone), summary retained so the user loses no input, clear primary retry and secondary edit action, sans-serif titles, no generation defects needing a fix.
- Open: a help "?" icon in the top bar has no destination (support is Backend Required: remove or mark "Скоро"); the title is indigo (token inconsistency); other error classes (validation 422, time slot taken 409, session expired 401) still need states; the copy promises "Данные сохранены" — the app must actually persist the draft (client requirement for Flutter).

## Round 13 (HS-018, FUTURE)
- Contract check: `services/home-services/api/openapi.yaml` defines `Status: [pending, confirmed, declined, cancelled]`. There is NO `completed` status, no status history and no per-step timestamps (only `createdAt`). The "Выполнен" order detail is therefore Future / Backend Required and is stored under `client/future/`; HS-023 (completed order) and HS-024 (history of completed orders) inherit the same limitation: history can only contain cancelled/declined/past-slot confirmed orders until a completion state exists.
- Visual review: clear green-neutral status pill with icon+text, timeline with check marks, sans-serif titles, no ratings/receipts/master names (as required). Open: the timeline shows invented timestamps (10:15/10:20/14:45) that the backend cannot provide; kebab menu (⋮) has no defined actions; "Повторить заказ" has no contract (would be a new createBookingRequest prefilled from the old order — feasible client-side); green is a new colour outside the Concept A indigo palette: define as a success status token.

## Round 14 (HS-023; HS-024 merged into HS-018)
- HS-023 shows only states the contract can produce (cancelled, declined, confirmed); there is no completed state, so the usual "Выполнен" history rows are absent by design (see Round 13). HS-024 "completed order" is covered by HS-018 (Future).
- Good: back arrow on a non-root screen (opened from Profile), segmented filter, status pills pair colour with text, sans-serif titles, "Отклонён" uses soft amber (not saturated red), no prices/ratings/master names.
- Open: status pills have no icon (HS-017/019 use icon + text; unify in the status-badge component); the filter "Подтверждён" is missing from the segmented control while the list shows a confirmed order (add "Подтверждённые" or use "Все/Активные/Завершённые" once a completed state exists); "Показаны последние 30 дней" has no matching contract parameter (list API has no date filter: client-side); empty state for no history not yet designed; the bottom 25 percent of the screen is blank (fine for a list).

## Round 15 (HS-026, FUTURE)
- No saved-address contract exists (address is free text inside createBookingRequest): screen is under `client/future/` with a "Скоро" pill and an info card; cards are muted and "Добавить адрес" has a disabled look.
- Good: sans-serif title, icon + label per address, clear disabled affordance.
- Open: the three address rows are illustrative and personal-looking: real data must never be shown in the live app until the backend exists; kebab menus have no defined actions (edit, delete, set default); the title and pill nearly touch the right edge at long KK/EN strings (check); the "Родители" icon is a family glyph, not a standard place icon; no empty state ("Адресов пока нет") designed yet.

## Round 16 (HS-027, FUTURE)
- No notification channel exists in the contract (no push, inbox or preferences): the screen is under `client/future/` with a "Скоро" pill, an info card and the heading "Примеры уведомлений" so the items are not read as real messages.
- Good: sans-serif titles, icon + text for each state (confirmed, declined, reminder), unread dot, no promotions.
- Open: the info card says "Мы работаем над улучшением сервиса" (generic marketing filler, shorten); the disabled switch looks off but not disabled (needs a clear disabled style); relative times ("2 мин назад") and the reminder item imply server-side scheduling that does not exist; item body text is grey on white and low contrast (not measured yet); the order-declined item text "выберите другое время" depends on HS-021's supported path (new request).

## Round 17 (HS-028, FUTURE)
- v1 rendered every text in a serif font despite the prompt (the prompt's Tailwind-style class hints were the likely trigger: avoid utility-class wording in prompts); fixed with one edit (v2 `6056ae1b…`).
- No support channel or contact policy exists; channels are disabled with "Скоро" and no real phone/e-mail/WhatsApp values are shown (owner must supply real contacts later; never invent them).
- Open: FAQ answers (e.g. "Когда я плачу за услугу?") are product/legal content the owner must approve before any copy is written; the info card filler "Мы работаем над расширением сервиса в Алматы" should be dropped; the pill "Скоро" appears both in the bar and on each channel (redundant).

## Round 18 (dark HS-019)
- Process finding: a design system created with `create_design_system` is NOT used by `generate_screen_from_text` until `update_design_system` has been called on it (the first dark attempt silently used Concept C: serif headlines, brass accent). After the update the asset became v2 with generated dark tokens. Two dark-intended screens now exist in Stitch; the first (`7ffe1092…`) is wrong and should be deleted by the owner.
- Dark render good: clear hierarchy, readable amber status pill, timeline states distinguishable by icon+text, cancel link uses the error palette (`#ec7c8a`, not saturated red).
- Open: invented subtitles "Поиск свободного мастера" and "Ожидание завершения" (no backend basis; remove); upcoming steps are low-contrast (about 3.5:1); radius resolved to 8 not 12 (token mismatch with light); "Связаться с поддержкой" is outlined and primary-looking despite being Future (use the disabled style).
- Only HS-019 exists in dark; the other screens still need dark variants (priority: HS-001, 002, 014, 017).

## Round 19 (PRO-001)
- Contract fit is good: only confirm and decline per request, no phone numbers, names, earnings or ratings. Status chip "Ожидает ответа" with number and slot; client comment shown (comment exists in the contract).
- Open: hamburger menu and bell appear without a destination (no notifications, no drawer content: remove or mark Future); tab "Отклонённые" is clipped at the right edge (scrollable chips need a fade hint or fewer tabs; KK/EN will be longer); "Отклонить" is one tap with no confirmation sheet while decline is irreversible (add a confirmation, HS-022 pattern), and "Подтвердить" has no undo; bottom nav icon for "Услуги" (crossed tools) reads as "settings/repair", acceptable; the page is long (2230 px) — three cards need a sticky filter bar; empty state ("Новых заявок нет") and offline state not designed; response time/SLA pressure is deliberately absent.
- The "Новые" count badge relies on a pending filter that the list endpoint may or may not support (check query params before implementation).

## Round 20 (PRO-003)
- Contract fit: list + create + deactivate exist; there is NO reactivate and no edit operation, and the design correctly shows no action on the disabled card. Hours and slot length fields exist in the Service schema (`hours`, `slotMinutes`).
- Good: no earnings/ratings/statistics, status chip (text, not colour only), disabled card visually muted, bottom nav selected state clear.
- Open: "Отключить" is one low-emphasis tap for an action that cannot be undone via the API (needs a confirmation sheet saying that re-enabling requires support/ops); "Добавить услугу" in the app bar is heavy: consider a FAB or bottom action; summary line from the schema (`summary`) is not shown; city is not shown; the muted card's price is still indigo (should dim); empty state (no services yet) not designed.

## Correction (found while designing PRO-004)
Earlier rounds (HS-007) stated that ratings/reviews are not backed by the backend. The OpenAPI `Service`/`CreateService` schema does contain optional nullable `rating`, `reviews`, `masterName`, `masterPhotoUrl` and `included[]`. Correct reading: these are partner-declared catalogue fields (not verified reviews, no review submission or moderation). Design rule: show rating/reviews on a service card ONLY when non-null and never present them as verified; reviews, rating submission, disputes remain Future. HS-007 findings about "invented" ratings should be read with this correction (the rating value displayed there is still illustrative data).

## Round 21 (PRO-004)
- Fields follow `CreateService` (city, title, summary, priceFrom, masterName, included[≤12], workStart/workEnd, slotMinutes 15–480; masterPhotoUrl optional; no rating/reviews inputs).
- Defects (open, not re-generated): time pickers show 12-hour "09:00 AM / 06:00 PM" while the API contract and Kazakhstan use 24-hour "09:00" (must be 24-hour); the amber validation hint "Начало должно быть раньше конца" is displayed although 09:00 < 18:00 (error state shown in a valid state: show only when invalid, with `invalid_hours` 422 mapping); "Отмена" appears twice (top bar and bottom); city field is a locked "Алматы" but the contract takes a lowercase slug pattern `^[a-z][a-z-]{1,39}$` (display name vs slug mapping is a client duty); the numeric price placeholder "5000" and name placeholder "Тимур Абенов" look like real data (use neutral placeholders); the slot presets 30/60/90/120 are a subset of the contract range (15–480): decide whether custom input is needed; "Необязательно" accordion hides the photo URL (https-only validation message not designed); no per-field error states, no success/failed publish states.

## Round 22 (CTRL-001)
- Contract fit: two fields exactly as `createPartner` (name, memberSubject) and the 409 `already_linked` state; the sidebar marks every other section "Скоро"; helper text forbids e-mail/phone as identifier (privacy-minded).
- Defects (open): a badge "Среда: Almaty Production" with a green dot was invented by Stitch — an ops console must show the REAL environment (DEV or PROD) from configuration, and a green "production" badge on a design is misleading (remove; design requirement: environment banner with distinct DEV colour); sidebar footer items are in English ("Settings", "Logout": RU/KK/EN needed and Settings is not a contract feature); disabled items use clock icons instead of section icons; the example subject `usr_982347102938` is fake data in an error state (acceptable placeholder, but never a real subject); the screen is mostly empty below the form (desktop fill); no success state (201) designed; no confirmation before creating a partner; role/audience requirement (role control AND audience zangar-control-api) is not visible to the operator (access-denied state needed: 401/403).

## Round 23 (BIZ-001)
- Good: real data (counts per status, active services) is separated from muted "Скоро" sections with a lock icon and one-line notes; no money figures, no names, no ratings; status tiles pair icon + text.
- Open: three count tiles are stacked and consume a full screen height (use a 3-column or 2-row compact tile, make the screen fit without scrolling); the pill "Активные" next to "Заявки" is ambiguous (filter? status?); "Партнёр: ИП Сервис Алматы" is placeholder text that looks like a real company: use "Название партнёра"; plural handling ("3 запроса", "5 запросов", "1 запрос") must follow RU/KK rules in code; the bottom nav "Заявки"/"Услуги" duplicate the Pro app screens: confirm in the product registry that Business = Pro features + team layer, otherwise this is scope creep; the service tile icon (cloche) is a food-service glyph, wrong for home repair.
- Business screens designed: 1 (overview). Not designed: requests list (same as PRO-001), services (same as PRO-003), profile, team (Future).

## Round 24 (FUT-01, FUT-02)
- FUT-01: clear Future marking (pill + info card), placeholder names "Мастер А/Б/В", initials avatars (no photos), no ratings, disabled "Выбрать". Open: a filter icon in the bar without function; the disabled buttons are readable but not obviously disabled (3.3:1-ish purple); "Опыт 5 лет" is invented data class (no contract).
- FUT-02 v1: Stitch embedded a mini screenshot of another app (master name "Азамат К.", a photo thumbnail, order №7812) and real-looking map tiles with street names inside the map block — both against the constraints (no real people, no real map provider look). Fixed with one edit (v2): fake data removed. NEW DEFECT: the replacement SVG map did not render in the exported PNG (broken-image alt text "Abstract Schematic Map", in English). Not retried (rule: no blind repeats); the future design must use a drawn placeholder, decided with the map-provider choice. The "Мастер в пути" ETA wording promises a precision (12 min) that no backend provides: label stays Future.
- Process finding: Stitch image sub-assets create extra project screens (`screenType: IMAGE`); the owner should clean up the project after review.

## Round 25 (FUT-03)
- Good: stars are visibly disabled with the caption "Оценка недоступна в этой версии", info card at the top, disabled submit button, no photos/names, "Скоро" pill. 
- Open: the kebab menu (⋮) has no function; "Отзыв увидят только после проверки" promises moderation that does not exist; the chips look like unselected-disabled but are not marked disabled; the order referenced (№4801 "Замена смесителя") only exists as a completed order, which itself is Future (HS-018). The partner-declared `rating`/`reviews` in the contract (see Correction) are a different thing from client reviews.

## Round 26 (FUT-04)
- Good: the screen explains the supported alternative (cancel and create a new request) and keeps that action active while the reschedule controls are visibly disabled; slot chips and day strip reuse HS-012/013 patterns; "Скоро" pill present.
- Open: both a back arrow and a close (X) are shown (redundant); the day strip shows no selected state and slots are pale (disabled text contrast intentionally low, but unreadable at about 1.5:1: acceptable only for a disabled future preview); "Отменить и создать новую" combines two operations (cancelBookingRequest + createBookingRequest) with no atomicity: the client must handle a failure between them (design the partial-failure message); no confirmation text about losing the current slot.

## Round 27 (FUT-05)
- Estimate, extra work and price approval are designed as ONE combined screen (a separate screen per step would only repeat the same card). The arithmetic is consistent (6 000 + 3 500 + 10 000 = 19 500 ₸).
- Defects (open, not re-generated): Stitch ignored the requested title: the bar says "Детали заявки" instead of "Согласование цены"; the buttons are square-cornered, unlike every other screen (radius token not applied: "Согласовать" is purple-grey and "Отклонить дополнительные работы" a grey rectangle, neither clearly reads as disabled); the info card is also square-cornered; the "ДОП. РАБОТА" tag is a dark filled chip with caps, heavier than other tags.
- Product risk: price approval changes the money flow ("от X ₸" with payment after work today). Needs owner decision plus backend contract (estimate resource, approval state, audit) before any implementation. Not an invented capability: labelled Future.

## Round 28 (FUT-06)
- Good: rounded 12px corners restored (explicit radius in the prompt worked), Future pill and info card, radios unselected, submit disabled-look, no refund promise or response-time promise, no photos/names.
- Open: the "Контекст" row is a label/value pair with a tiny label (use the summary-card component); the reason list has no selected state shown and "Другое" does not reveal a mandatory text hint; copy "Мы рассмотрим обращение и свяжемся с вами" implies a contact channel that does not exist (support is Backend Required, see HS-028); legal/consumer-protection wording (dispute handling) needs owner and legal review, not design; the screen depends on completed orders (HS-018, Future).
- Process note: adding "12px rounded" explicitly to the prompt fixed the square-corner defect seen in FUT-05.

## Round 29 (FUT-07 payment)
- Good: "Скоро" pill plus info card state clearly that online payment does not exist and payment is made after the work; no card numbers, brand logos or bank names; disabled "Оплатить" with lock icon; 12px corners; sans-serif fonts correct.
- Open: invented address "Алматы, ул. Желтоксан, 148" (not part of the prompt; replace with placeholder or remove); disabled method rows are very low contrast (decorative only, acceptable for disabled state but the "Скоро" label inside them fails 4.5:1); the "Скоро" pill is shown three times (redundant); the amount 4 000 ₸ is illustrative: real price is only "priceFrom" in the contract; screen must not be built until a payment backend and legal/provider decision exist.

## Round 30 (FUT-08 before/after photos)
- Good: Future pill and info card, empty placeholder tiles without real photos or people, 12px corners, fonts correct, no invented data.
- Open: background is pure white instead of the off-white #FAF7F2 token; the disabled "Добавить фото" button is translucent indigo with white text (about 2.9:1, and it still looks tappable; use the neutral disabled style from FUT-07); large empty area under the tiles; photo upload/storage has no backend support (see capability matrix), so the screen is design-only.

## Round 31 (FUT-09 master replacement)
- Good: off-white background correct, neutral grey disabled button with lock (explicit "NOT indigo" fixed the FUT-08 defect), unselected radios, no names/photos/ratings/phones, Future pill + info card pointing to the real workaround (cancel and recreate, which the contract supports).
- Open: invented subtitle "Установка сантехнического оборудования" (not in the prompt); the status pill "Ожидает подтверждения" wraps onto two lines; the reason "Мастер не отвечает" presumes response tracking that does not exist; the order summary mixes number, title and status without hierarchy. Design-only until a replacement operation exists.

## Round 32 (HS-001 dark)
- Good: dark tokens applied correctly (#0d0e13 background, #171922 cards, #b8c4ff primary), readable hierarchy, 2-column category grid, active bottom-nav state, fonts correct, no photos or ratings.
- Open: invented user name "Zangrar" (typo and not from the prompt; use no name); bell icon implies notifications, which are not in the backend (see matrix); invented durations "1-2 часа" / "45 мин" (not contract fields; remove); service descriptions and "с гарантией" are invented claims; "Заказать" buttons duplicate the card tap target; icons are weak for "Ремонт техники" (toolbox) and "Мелкий ремонт" (download icon); "Смотреть все" and "Все" duplicate. Light HS-001 should be checked for the same invented items.

## Round 33 (dark equivalent of HS-004, service list; registry ID HS-004D, renamed from HS-002)
- Good: clean, no invented names, ratings, durations or bell icon (explicit negatives in the prompt worked); correct tokens, readable prices (primary on surface), chevron affordance, selected chip clear.
- Open: filter chips "Недорогие" and "Сегодня" have no backend support (listServices has no such filters; same defect as light HS-002 and must be removed or marked Future); the active bottom-nav pill is neutral grey instead of the indigo container used in dark HS-001 (nav component inconsistent between generations); descriptions are illustrative (summary is a contract field, text is not real data); large empty area (empty/loading states needed).

## Round 34 (HS-014 dark)
- Good: correct tokens, every row matches a contract field (service, date, time, address, comment), no invented prices or names, primary button contrast (dark text on #b8c4ff about 9:1 by token values), honest note that payment is after the work.
- Open: label and value text sit on different baselines in each row; no per-row edit affordance (user must go back); "Назад" text button duplicates the app-bar back arrow; no submitting/error/offline states (error codes from createBookingRequest are not shown); the note has no container or icon; the sample address and comment are illustrative.

## Round 35 (HS-017 dark)
- Good: amber and green status pills are readable on dark and do not wrap (explicit instruction worked), tabs with indigo underline, no invented names, prices or ratings, tokens correct. Only the contract statuses pending/confirmed are shown.
- Open: a stray header "Сантехника" appears above the title "Заявки" (Stitch carried over context from the previous screen; must be removed, do not use this PNG as the final); the active bottom-nav pill is neutral grey, not the requested #334282 indigo container (same nav inconsistency as HS-002 dark); status is conveyed by colour plus text (ok), but pill border contrast is low; no empty/loading/error states; the "История" tab needs cancelled/declined handling (no completed status in the contract).

### Round 35 fix (HS-017 dark v2)
- One `edit_screens` call removed the stray "Сантехника" header and applied the indigo #334282 container to the active nav item; the PNG in client/dark was replaced with v2 (`1cb286524fe046bab986f6aced40420d`).
- Still open: the app bar area is now an empty band above "Заявки" (title sits lower than on other screens); status pill border contrast is low; no empty/loading/error states; "История" needs cancelled/declined handling.

## Round 36 (PRO-002 request detail)
- Good: every row matches a BookingRequest field (service, date, time, address, comment); amber status pill on one line; confirm/decline pair maps to confirmBookingRequest and declineBookingRequest; no invented client data; off-white background and indigo primary correct.
- Open: the contract exposes no client name or phone, so the master has no way to contact the client (the comment "позвоните" implies one): product gap for the owner, not a design fix; no confirmation sheet for "Отклонить" (irreversible: designed separately as PRO-005, not yet generated); no loading/error/409 state for a request that is no longer pending; app-bar title is not clearly bold; the primary and secondary buttons have unequal widths.

## Round 37 (PRO-005 decline sheet)
- Good: clear destructive hierarchy (red filled "Отклонить", neutral "Не отклонять"), honest copy that the action is irreversible (matches the contract: decline is final), dimmed background keeps context, drag handle, off-white sheet, no invented client data or reason field (the contract has no reason).
- Open: both buttons are fully pill-shaped (about 48px radius) instead of the 12px radius token; the dimmed summary card differs from the PRO-002 layout (label "УСЛУГА" over title, status pill wraps onto two lines); red #B3261E on #FAF7F2 is about 6.5:1 by token values (white text on red about 7:1), fine, but destructive/error colours are not yet in TOKENS.md as a named pair; no loading or 409 (already processed) state; no screen-reader focus/escape behaviour specified for the sheet.

## Round 38 (CTRL-002 access denied)
- v1 ignored "no English words" and added "Coming Soon" x3, "Settings" and "Logout" to the sidebar (same defect as CTRL-001). One `edit_screens` call removed them; v2 `6273e6703ed843b89a4b521fe76dfe0f` is the exported PNG.
- Good (v2): Russian-only, no environment badge, no invented names or statistics, centered 403 message with a recovery action ("Выйти"), tokens correct.
- Open: wordmark "ZANGAR Control" is English by brand (decide with owner); a user without the control role should arguably see no "Партнёры" nav at all; the 403 copy says "Обратитесь к администратору" but no contact exists; the "Партнёры" active chip uses a greyish tint instead of the indigo-tinted token; no 401/expired-session variant; CTRL-001 still has the English "Settings"/"Logout" and the invented environment badge (not fixed).
