# Screen 46 - Photos before work
Reference `WhatsApp Image 2026-12-12 at 22.22.36 (4).jpeg`; capture `capture photo flow 46 49 50 51 52` (pro46), 450x800 headless, light only (not device/DEV).
Round 1 (major): stacked outline Camera/Gallery buttons; plain "no photos" text instead of drop zone; large title with no subtitle; tips icons without chips.
Round 2 (fixed): two tonal side-by-side buttons (Сделать фото / Выбрать из галереи), outlined drop zone "Добавьте фото", AppBar title + order subtitle, section title "Фотографии", tip icons on circle chips.
Kept deviations: no order photo thumbnail or chevron (API has no job photo; order card is the existing wrench tile); no "(0 из 10)" counter (no photo limit in the contract); hint text says "Сделайте фото до начала работ" not "2-10 фото"; drop zone border is solid, not dashed; no more-menu in the header.
Status DESIGN_LOCAL_VERIFIED.

## Finishing pass
Finishing pass (2026-12-24): headless capture (not device/DEV) compared with the exact reference; image `compare-finish.png` (reference | capture | 50% overlay).
Hint card moved above the photo counter, counter in parentheses, dashed drop zone.
Remaining deviations: No order photo/chevron or menu; real limit 20; hint without "2-10". Cream background is the app theme.
Verdict of the headless visual comparison: PASSED. Matrix status unchanged.
