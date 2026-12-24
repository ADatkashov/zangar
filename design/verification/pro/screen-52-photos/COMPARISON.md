# Screen 52 - Photos after work
Round 1 only (audit). Reference uses another header variant (green ZANGAR Pro bar; first variant wins) and a grid of uploaded photos with delete icons and a "Перейти к итоговому отчёту" button. The app after-photo screen is the same PhotoKindScreen as 46 (now with the new empty state); uploaded photos are listed as rows, not a grid, and no photo URL/thumbnail API is used. GAP (major): thumbnail grid. Status AUDITED.

## Round 2 (this change)
Code: uploaded photo rows now show a real thumbnail (`PhotoThumb`, short-lived view URL, neutral tile fallback) instead of a generic icon, closing part of the "thumbnail strip/grid" gap. The headless capture (`compare-round2.png`) is the empty state, so the thumbnails themselves are not visible in a render (no network images in the harness): this part is unit-verified only by analyze/tests, not visually. Still open vs reference: 2-column grid with delete badges, "N из 20" counter header, upload-queue screen and error modal. Status stays AUDITED.

## Round 3 (photo grid + counter)
Code: `lib/ui/photo_grid.dart` (new) renders uploaded photos of the kind as a 2-column grid of real thumbnails (`PhotoThumb`, view URL via `photoViewUrl`, 14 px radius, tap opens the existing full-size dialog, keys `photo-<id>` kept) and a header with the `N из 20` counter (`photos-counter`). The limit 20 is the server cap `WorkPhotoService.MAX_PHOTOS_PER_JOB` (per job, all kinds together), mirrored as `maxPhotosPerJob`; N is therefore the number of uploaded photos of the whole job, not only of this kind. Upload progress/error/retry rows are unchanged. The capture now seeds 3 uploaded "after" photos with in-memory gradient images (`PhotoThumb.provider` test hook), because the harness has no network.

Images: `compare-round3a.png` (square tiles) and `compare-round3b.png` (tiles at 0.78 aspect, final). Left reference, middle capture, right 50% overlay.

Delta (final):
- Grid with real thumbnails, 2 columns, counter in the header: closed (minor: the reference is a mosaic with one large tile spanning two rows; ours is a uniform grid, third photo wraps to a new row).
- Delete badge on tiles: NOT implemented on purpose. The Pro API (`JobsApi`) has reserve/confirm/view only, no delete endpoint; a badge would be a dead control.
- Not matching (unchanged, outside this task): green "ZANGAR Pro" header variant and the order card with status badge/tap icon are not on this screen; the dashed "Добавить фото (до 20 фотографий)" tile is shown only in the empty state, with camera and gallery buttons below the grid instead; the bottom button says "Продолжить" instead of "Перейти к итоговому отчёту".
- Photos in the capture are synthetic gradients, not the reference faucet pictures.
Status stays AUDITED (full screen not yet matching).

## Round 4 (add tile) - compare-round4-add-tile.png
New `photo_add_tile.dart`: dashed "Добавить фото (до 20 фотографий)" tile under the grid on the dedicated screen when photos exist, uploads are allowed and the 20-photo cap is not reached; tap opens the camera (Сделать фото / Выбрать из галереи remain below). Empty state keeps `photo-dropzone`. Remaining: tile sits outside the reference's white photo card (capture harness uses a different screen chrome), no delete badge (no API).

## Round 5 (mosaic, 2026-12-23) - compare-round5-mosaic.png
Code: `PhotoGrid` renders the reference mosaic when 3+ photos exist: the first photo spans two rows on the left, the next two stack on the right; further photos continue as a 2-column grid. Test updated (photos_test).
Closed: mosaic tile arrangement (was minor delta). Remaining: no delete badge (no delete API - would be a dead control); bottom button stays «Продолжить» (it returns to the completion screen, not a distinct report route, so «Перейти к итоговому отчёту» would be inaccurate); order card with status/address and the green header are shell/other-screen chrome; capture harness shows the screen scrolled and tiles are gradient fixtures. Status stays AUDITED.

## Round 2026-12-24 (compare-final.png: reference | capture | 50% overlay)
Fixed: order card with status pill and address; framed «Фотографии после работ N из 20» card with mosaic and add tile (tile asks camera or gallery, so the two extra buttons are gone); «Перейти к итоговому отчёту» button with icons opens the final report for a job in progress; tips only before the first photo.
Remaining: delete badges (the Pro API has no photo delete); the in-body title block (title is in the app bar) and green ZANGAR Pro header variant (minor). Tiles are gradient fixtures.
Verdict: PASSED visual comparison with the recorded deviations.
