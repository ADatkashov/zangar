# Screen 61 - Client reviews
Round 1 audit (capture 'capture lists' pro61, headless 450x800). Structure matches: rating summary, filter chips by stars with counts, review cards with stars, text, order line. Deviations: no reviewer name/avatar (client identity hidden from Pro by rule); rating chip 'Мой рейтинг' link and count tile differ; app shows an Опубликован badge not in the reference; reference has a Отзывы bottom tab, the app keeps 4 tabs (reviews reached from Profile). Status stays AUDITED.

## Round 2 (evidence compare-round2.png, after-round2*.png)
Deltas fixed: summary card is now two cells with a divider (average with a gold star + "Средний рейтинг" / published count + "отзывов") like the mock; star chips are compact with the mock's selected state (pale fill, green outline, green text); review cards show stars + score and the date (10 дек. 2026) in one top row, the FULL comment (was cut to 2 lines) and a footer strip with the service and "Заказ №…"; the "Опубликован" badge is no longer drawn on published reviews (only the not-published state is marked).
Kept deviations: no reviewer name/avatar (client identity hidden from Pro by rule); the "Мой рейтинг >" chip is not drawn (no target screen - no dead control); per-service icons are a generic wrench (no category art in contract); Pro type scale is larger than the mock's (global theme, not changed here); 4-tab bar kept.
Checked: 369x800, 320 dp, dark.

## Round 3 (evidence compare-round3.png, after-round3*.png)
Delta fixed: the footer strip of a review card no longer squeezes the service name to two lines ("Ремонт смесителя" wrapped at 369 dp) because the order number now takes its natural width (capped at 150 dp, wraps only at very large text). Checked 369x800 and 320 dp.
Remaining: reviewer name/avatar (identity hidden), "Мой рейтинг" chip (no target), the mock writes "Заказ Z-100147" while the app uses the shared "Заказ №…" string (other Pro references use №, first variant kept), rating tile typography larger than the mock (global theme).

## Round 4 (2026-12-24, evidence compare-round4.png: reference | capture | overlay)
Fixed: the third summary cell «Мой рейтинг >» now exists and opens ref 63 (it drops under the figures on narrow/large text); chips have gold stars and all five fit at 369 dp; empty star is solid grey; date is flush right.
Verdict: PASSED visual comparison with recorded deviations.
Remaining: reviewer name/avatar (identity hidden by rule); per-service icons (no category art); app header, «Отзывы» tab (4-tab rule); larger type scale; «Заказ №» string.
