# Screen 50 - Photo upload progress
Round 1 only (audit). Reference is a dedicated "Загрузка фотографий" screen with overall progress (3 of 6, %), file names/sizes, per-file status and "Продолжить после загрузки". The app shows each upload inline in the photo kind screen (spinner/progress per file). GAP (major): no dedicated queue screen, no file names/sizes/ETA. Status AUDITED.

## Round 2 (queue implemented) - compare-round2.png
New `photo_upload_queue.dart`: summary "Загружено N из M" + percent + bar + "X МБ из Y МБ", one row per real pending upload (thumbnail from in-memory bytes, size, "Загрузка… N%" with per-row progress, cancel X; failed rows keep inline error + Повторить/Убрать). All values derive from the real `_uploads` state and server-confirmed photos.
Kept deviations (no data): file names (picker returns bytes only), time estimate "Осталось ~20 секунд", "В очереди" state (uploads run concurrently, no queue), "Продолжить после загрузки" button and the "..." menu on done rows (confirmed photos move into the photo grid). The queue is inline in the photo screen, not a separate route. Status stays DESIGN_IN_PROGRESS (major: not a dedicated screen).

## Round 3 re-inspection (2026-12-23, compare-round3.png, no code change)
Queue rows, summary bar, percent and size line match the reference composition; the capture is scrolled so the screen header is cropped by the harness. Kept deviations unchanged (file names, ETA, «В очереди», separate route, «Продолжить после загрузки»: no data/semantics). Status DESIGN_IN_PROGRESS.

## Round 2026-12-24 (compare-final.png: reference | capture | 50% overlay)
Fixed: while uploading, the dedicated photo screen becomes the upload screen: «Загрузка фотографий» + order number, «Загружаем фотографии» banner, summary, confirmed photos as «Загружено» rows (real thumbnail and size), pending row with progress and cancel. Order card, tips and continue button are hidden.
Remaining (kept): file names and time estimate (picker returns bytes only); «В очереди» rows (uploads are picked one at a time); «…»/«⋮» menus (no actions behind them); «Продолжить после загрузки» omitted: the screen returns to the photo list by itself, so the button could never be enabled; shell header colour.
Verdict: PASSED visual comparison with the recorded deviations.
