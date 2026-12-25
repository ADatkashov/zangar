# Screen 49 - Photo preview
Round 1 only (audit). Reference is a gallery preview with a Результат работ caption card, thumbnail strip and prev/next arrows; the app preview shows one picked photo with kind badge and Удалить / Использовать фото actions (same layout of the bottom actions). The capture fixture is a 1px image so the photo area is blank. GAP (major): no thumbnail strip/arrows/caption (caption not in API; one photo is previewed before upload). Status AUDITED.

## Round 2 re-inspection (2026-12-23, compare-round2.png, no code change)
Reference: gallery preview with ‹ › arrows, thumbnail strip, «Результат работ» caption card, Удалить / Использовать фото. App: single picked photo with kind badge, same bottom action pair (matches). Deltas: arrows/strip/caption (blocker-level for the gallery composition, but the preview shows ONE photo before upload and the API has no caption or multi-photo draft; kept, honest absence); header band/photo counter «Фото 2 из 5» absent (one photo). Capture photo area is blank (1 px fixture, no network). Status stays AUDITED.

## Round 2026-12-24 (compare-final.png: reference | capture | 50% overlay)
Fixed: badge reads «После работ» / «До работ»; capture now renders a picture (in-memory gradient), on the real dedicated screen.
Matches: title bar, rounded photo with badge top-left, Удалить / Использовать фото pair.
Remaining: thumbnail strip, ‹ › arrows and counter «Фото 2 из 5» (major: the picker hands over one photo and it is previewed before upload; there is no multi-photo draft flow); «Результат работ» caption card (no caption field in the API); overflow menu.
Verdict: NOT passed (gallery composition).

## Round 2026-12-25 (compare-gallery.jpg: reference | light | dark)
The gallery now takes several photos at once; the preview has the counter «Фото 2 из 5», ‹ › arrows, swipe and a thumbnail strip, and «Удалить» drops the shown photo. Two compare rounds: the first showed the fifth thumbnail cut off (tile 72 -> 66) and a low-contrast badge in dark theme (fixed green).
Deviations kept: no «Результат работ» caption card (the API has no caption field); no overflow menu (no actions for it); arrows are hidden at the first and last photo; the camera still returns one photo per shot.
Evidence is a headless 400x800 render with gradient placeholders, not a device or DEV capture. The system gallery picker was not exercised on a device.
Verdict: composition matches apart from the recorded deviations.
