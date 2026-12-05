# Backend capability matrix (source: services/home-services/api/openapi.yaml at main, 13 operations; apps/zangar_client)
Status: Supported = contract exists; Partial; Future/Backend Required = no contract (design allowed, must be labelled).

| Capability | Contract | Status | Screens |
|---|---|---|---|
| Service catalog list/detail (active services of a city) | listServices, getService | Supported | HS-001, HS-007 |
| Category tree, subcategories, dynamic categories | none | Future/Backend Required (brief requires backend-managed categories) | HS-002, HS-003 |
| Search, filters, sort, favorites, recent queries | none | Future/Backend Required | HS-004..006 |
| Day slots (Asia/Almaty, busy slots flagged) | listSlots | Supported | HS-012, HS-013 |
| Address text (street, apartment) | in createBookingRequest | Supported (text only) | HS-010 |
| Saved addresses, map pin, service-area check | none | Future/Backend Required (Maps) | HS-010, HS-011, HS-026 |
| Task description / comment | comment field | Supported (comment) | HS-008 |
| Photo upload | none | Future/Backend Required | HS-009 |
| Create request (idempotent, 409 slot_taken) | createBookingRequest | Supported | HS-014, HS-015 |
| Statuses pending/confirmed/declined/cancelled | getMyBookingRequest, list | Supported | HS-017..022 |
| Cancel request | cancelBookingRequest | Supported | HS-022 |
| Partner confirm/decline, partner offers | partner endpoints | Supported (API only; no Business app) | Business |
| Control: onboard partner | createPartner | Supported (API only) | Control |
| Price: from-price only | priceFrom on service | Partial (no estimate, extras, price change) | HS-014 |
| Specialist profile/selection/ratings/reviews | none | Future/Backend Required | future/ |
| Tracking, ETA, live map | none | Future/Backend Required | future/ |
| Reschedule, replace master, disputes, payments, notifications, support | none | Future/Backend Required | future/ |
| Pro app, Business dashboard, Control registries/RBAC/audit/feature flags UI | none | Future/Backend Required | pro/business/control |
| Completed order state, status history, per-step timestamps | none (`Status` = pending, confirmed, declined, cancelled; only `createdAt`) | Future/Backend Required | HS-018 (future), HS-023/HS-024 history of completed orders |
| Submit failure states (network, 409 slot taken, 422 validation, 401) | Error schema with code/correlationId | Partial (client must map codes; draft persistence is a client duty) | HS-015 |
| Photo attachments | none | Future/Backend Required | HS-009 (future) |
| Push notifications, in-app inbox, notification preferences | none | Future/Backend Required | HS-027 (future) |
| Support channel (chat, phone, e-mail) and FAQ content | none (no contact policy) | Future/Backend Required | HS-028 (future), "Связаться с поддержкой" button in HS-019/HS-025 |
| Partner request inbox: list, confirm, decline | listPartnerBookingRequests, confirmBookingRequest, declineBookingRequest | Supported | PRO-001 |
| Partner service catalogue: list, create, deactivate | listPartnerServices, createPartnerService, deactivatePartnerService | Supported | Pro services screens (not yet designed) |
| Partner create (control/ops) | createPartner (`/api/v1/control/partners`) | Supported (only control operation) | Control screens (not yet designed) |
| Partner earnings, schedule/calendar, availability, client phone/name, in-app chat | none | Future/Backend Required | not designed; never show on Pro screens as active |
| Service fields rating (0–5), reviews (count), masterName, masterPhotoUrl (https), included[] (≤12), workStart/workEnd, slotMinutes (15–480) | CreateService/Service schema; all optional except city, title, summary, priceFrom, masterName | Supported as PARTNER-DECLARED data (nullable); not verified reviews, no review submission, no moderation | HS-007 (rating/reviews shown only if present), PRO create-service form |
