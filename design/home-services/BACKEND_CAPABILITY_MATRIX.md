# Home Services capability matrix

Baseline `main d4b198a`, OpenAPI 1.5.0 (51 operations), Flyway V7 (V7 is merged but NOT yet applied on DEV). The API column describes merged code. See [audit](IMPLEMENTATION_AUDIT.md) for DEV, CI and acceptance evidence and [screen registry](SCREEN_REGISTRY.md) for the historical Stitch exports.

| Capability | API | Applications and design |
| --- | --- | --- |
| Active catalog and detail by city | `listServices`, `getService`; returns up to 100 entries per city | Client live API, HS-001/007. |
| Categories, filters, favorites, search | Pending | Client references HS-002–006. |
| Almaty work slots | `listSlots`; past and busy slots are unavailable | Client, HS-012/013. |
| Booking address and task note | `createBookingRequest` with street, apartment and optional `note` (500 chars) | Client form, HS-008/010. Saved addresses, geocoding and zones are pending. |
| Booking creation | `createBookingRequest`; idempotency key; 409 `slot_taken`, 400 `validation_failed`, 422 `invalid_slot` / `idempotency_key_reused` | Client, HS-014–016. |
| Lifecycle and history | Consumer list, detail, cancel, reschedule and timeline. Business confirm, decline, assign/replace, cancel and reschedule. Pro accepts, declines, departs, arrives, starts, completes or hands back. | Client status/history and Pro/Business core lifecycle shipped. Several UI actions still pending (Client cancel/reschedule, Business reschedule, richer role-specific timelines). HS-017–024, FUT-04, FUT-09. |
| Partner team and specialist linking | Partner list specialists, Control create specialist under a partner | Business team read-only; Control UI pending. |
| Offers, prices and hours | Partner list, create, deactivate. Response contains inactive offers with no active flag. | Business editor pending. PRO-003/004 are partner-service design references. BIZ-001 active-service KPI requires an explicit status or filtered contract. |
| Partner-declared catalog rating/count | Optional input fields `rating` and `reviews`; response `Service.master.reviews` is non-null and zero for an omitted count | Catalog data is partner-declared. It does not aggregate booking reviews or indicate verification. HS-007. |
| Estimates and extra work | Pro proposes/withdraws, Client approves/rejects, Business reads. Open proposal blocks completion. | Client and Pro implemented, Business UI pending. FUT-05. |
| Order completion confirmation | Pro completion exists; customer confirms via `POST /booking-requests/{id}/confirm-completion` (idempotent, 409 `dispute_open`), reads `GET .../completion`; a refusal is a dispute (no separate refusal state, owner may change this) | Client has completed history and reads completed status, HS-018/023. |
| Photo evidence | Pro reserve/confirm, Client and Business list uploaded metadata; default `503 storage_not_configured`. | Private download, actual object validation and lifecycle, S3 adapter, all photo UI and Control evidence pending. FUT-08. Photos attached at initial booking (HS-009) have no contract. |
| Booking review | Consumer creates/reads one review per completed order; Business reads own booking review | Client form and saved review (FUT-03) pending at baseline. No Control review registry or moderation contract. |
| Disputes | Consumer opens and lists; Business lists its own booking disputes; Control lists open and resolves/rejects. One open dispute per completed booking. | Client form and history (FUT-06), Business read UI and Control queue/decision UI pending. Evidence attachments pending. |
| Administration | Control onboard partner, link specialist, read booking audit, list and decide open disputes | Control application pending. CTRL-001/002 cover partner creation and access denied. Full registries and scoped management endpoints pending. |
| Tracking/ETA/Maps, payments, notifications, support | Pending | FUT-02/07, HS-011/026/027/028. Availability depends on server capabilities. |
