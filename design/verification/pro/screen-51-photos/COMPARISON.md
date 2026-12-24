# Screen 51 - Photo upload error
Round 1 only (audit). Reference is a modal "Не удалось загрузить фото" with connection hint, Повторить and Отмена over the queue. The app shows an inline error message with Повторить / Убрать under the failed photo. GAP (major): dialog form and queue context absent. Status AUDITED.

## Rounds 2-3 (modal implemented) - compare-round2.png, compare-round3.png
New `photo_upload_error_dialog.dart`: shown automatically on a real failed upload (offline, storage off, limit, stage over, generic) with the real error message; red image+badge icon, title, close X, Повторить (retry, reuses the reservation) and Отмена (dismiss, the failed row with Убрать stays in the queue). The "Нет стабильного соединения" row appears only for the real offline failure (no info icon - nothing to show). Round 3: title shrunk to a single line like the reference. Remaining: dialog is narrower-padded than the reference, body is the real (longer) error text, not the reference sentence.

## Round 4 re-inspection (2026-12-23, compare-round4.png, no code change)
Modal composition, icon, title, connection row, Повторить / Отмена match. Deltas (minor): dialog body is the real server error text (longer than the reference sentence); no info icon on the connection row (nothing to show). Status DESIGN_IN_PROGRESS.

## Round 2026-12-24 (compare-final.png: reference | capture | 50% overlay)
Fixed: white dialog surface; the upload screen (banner no longer claims an upload in progress after failure) with rows sits behind it.
Remaining (minor): body is the real error text; no info icon on the connection row (nothing to show); failed row keeps inline Повторить / Убрать under the dialog.
Verdict: PASSED visual comparison with the recorded deviations.
