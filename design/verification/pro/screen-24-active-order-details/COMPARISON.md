# Screen 24 - Active order details
Reference `WhatsApp Image 2026-12-12 at 22.22.32.jpeg`; capture `capture job screens` (pro24), 450x800 headless render (not device/DEV). One compare round, no code change: DESIGN_LOCAL_VERIFIED (re-audited), not VISUAL_VERIFIED.
Matches: header/back, order number + status pill, service tile and title, date/time row, address row with chevron, client row with call button, description card, primary action.
Deltas (kept, reasons): status stepper on top is the real lifecycle (Принят/В пути/На месте/В работе/Выполнен with real timestamps; not in the mock); client shows only "Айнур М." and no phone number or chat (Pro never sees consumer name/phone; no messaging in MVP); "Материалы" block and "Временной слот 2 часа" tile absent (no API fields); no ЖК/address line 2; bottom bar has Отказаться + Выезжаю instead of one "Начать выезд" (real transition, decline is allowed from Accepted); no "..." menu (no actions to put in it).

## Round 2 (headless 512x768, 320 dp kk 200 % and dark checked)
Reference vs `after-round2.png` (`compare-round2-after.png`).
Deltas found: no slot-length cell next to the date (major, real data: slotEnd-slot); single full-width CTA "Начать выезд" with nav icon vs our Decline + "Выезжаю" bar (kept: decline is a real action); stepper shown in ours, absent in the ref (kept: real server timestamps); client name/phone/chat, category line, materials list and address sub-line absent from the API (honest absence).
Fixed: "Временной слот / 2 ч" cell beside the date (hidden below 400 dp or enlarged text to avoid overflow, keyed `job-slot-duration`).
