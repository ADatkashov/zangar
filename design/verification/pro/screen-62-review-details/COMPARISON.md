# Screen 62 - Review details
Round 1 audit (capture pro62). Structure matches: order link row, stars + score + date, review text, criteria, К заказу. Deviations: no client name/avatar and no review photos (not exposed to Pro); no 'Мой ответ' reply block or Написать клиенту (no reply API; Pro must not contact the client directly); criteria rendered as check chips. Status stays AUDITED.

## Round 2 (evidence compare-round2.png, after-round2*.png)
Deltas fixed: review block order now date -> stars on the left with the large score on the right (was stars first); long date "11 декабря 2026, 16:45"; the status badge is shown only for a not-published review; comment text 15 sp; criteria chips compact with check / dash icons; "К заказу" has the trailing arrow like the mock. Extracted into review_details_screen.dart (reviews_screen.dart shrank by ~370 lines).
Kept deviations / absent data: reviewer name+avatar (identity hidden), review photos, "Мой ответ" reply block and "Написать клиенту" button (no contract fields/endpoints), the criteria block is real data the mock does not show.
Checked: 369x800, 320 dp, dark.

## Round 3 (evidence compare-round3.png)
Re-captured and compared with the exact reference: no new delta that the contract supports. Remaining as in round 2: reviewer name/avatar, review photos, "Мой ответ" and "Написать клиенту" (no fields/endpoints); status badge shows the real order status instead of the mock's "Завершён".

## Round 4 (2026-12-24, evidence compare-round4.png: reference | capture | overlay)
Only change: empty stars are solid grey (shared widget). Compared again at 738x1600.
Verdict: PASSED visual comparison with recorded deviations.
Remaining: reviewer name/avatar, review photos, «Мой ответ», «Написать клиенту» (no contract); at 369 dp the status pill sits on the subtitle line so the order number is not cut; criteria chips are real data the mock lacks; app header/tabs.
