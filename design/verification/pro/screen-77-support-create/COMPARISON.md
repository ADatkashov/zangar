# Screen 77 - Create ticket
Reference: `design/home-services/pro/WhatsApp Image 2026-12-12 at 22.22.42 (5).jpeg`.

Round 1 audit (capture pro77): the reference has Категория, Тема, Описание (92/1000), Вложения and Отправить; the app had Категория and Описание.

Rounds 2-3 (compare-round2-before.png -> compare-round3.png, after-369x800.png, after-320-dark.png) fixed on tokens:
- white card surface instead of tinted scaffold; 20 sp bold title; headset icon on the category card; label/field spacing
- description box with the live `N/1000` counter inside its bottom-right corner (real max: `SupportRequestInput.message` maxLength 1000, min 5)
- Отправить pinned to the bottom with the outlined send icon; error text shown under the field
- kept `ProUnsavedGuard` and keys `support-category-field`, `support-cat-*`, `support-message`, `support-send`
- 320 dp dark capture: no overflow, counter and button legible

Honest absences (no dead controls):
- Тема: `SupportRequestInput` has only category, bookingId, message, photoIds; no subject field.
- Вложения / Добавить файл: `photoIds` exists, but photo reservation is only `POST /me/support-requests/{id}/photos` (consumer); there is no `/pro/support-requests/{id}/photos` endpoint, so a Pro attachment cannot be uploaded. Needs a backend endpoint.
- Категория values are the real enum (order/payment/app/other), not the mock's "Техническая поддержка".
- Status bar / home indicator in the reference are device chrome, not captured by the harness.

Status stays PARTIAL (blocked on Pro photo endpoint and subject field).

## Round 4 re-check (evidence compare-round3-recheck.png, after-round3.png)
Re-captured against the exact reference: no further delta that the contract supports. Тема and Вложения remain honest absences (no subject field; no Pro photo endpoint); Категория lists the real enum.

## Final pass 2026-12-24: visual comparison NOT PASSED
`compare-final.png` (reference | app, headless capture). No change in this pass. 'Тема' and 'Вложения' blocks are absent: the Pro create request has no subject field and there is no Pro photo upload endpoint. Category values are the real enum.
