# Screen 65 - Dispute details
Round 1 audit (capture pro65). Order card with status, reason card, status timeline, messages with composer present. Deviations: no participants block (client name/phone hidden by rule), no dispute materials/photos strip and no Добавить материалы / Написать в поддержку actions (not in the API); messages empty in the fixture; composer button reads Отправить клиенту. Status stays AUDITED.

## Round 2 (evidence compare-round2.png, after-round2*.png)
Deltas fixed: block order now matches the mock (order card, reason, thread, review-status stepper; was status before thread); reason heading is the mock's sentence ("Не устраивает качество работы", per reason code, RU/KK/EN) instead of the single word "Качество". Details extracted into dispute_details_screen.dart.
Kept deviations / absent data: dispute participants (client identity hidden by rule), dispute materials/photos and "Добавить материалы" / "Написать в поддержку" actions (no contract); the order card shows no slot line because ProDispute does not parse `slot` (present in the API, model file outside this task); "Написать сообщение" is the existing inline composer; type scale larger than the mock (global theme).
Checked: 369x800, 320 dp, dark.

## Round 3 (evidence compare-round3.png, after-round3*.png)
Contract check first: `ProDispute` in `services/home-services/api/openapi.yaml` DOES carry `slot` (date-time); the Pro model simply did not parse it. `ProDispute.slot` (optional) is now parsed in `JobsApi._proDispute` and the order card draws the mock's calendar line (`10 дек, 09:00`, key `dispute-slot`) under the service line; nothing is drawn if the API omits it. Checked 369x800, 320 dp, dark. Widget test asserts the slot line.
Remaining (unchanged, no contract data): participants block (client identity hidden by rule), materials strip, Добавить материалы / Написать в поддержку, the mock's inline "Написать сообщение" row (app keeps the composer); the mock slot shows a time range, the API has the start only; Pro type scale is larger than the mock.

## Round 4 (2026-12-24, evidence compare-round4.png: reference | capture | overlay)
Fixed: order card date has the year; thread heading is «Переписка по спору»; capture now seeds real-shaped messages so bubbles are compared (the thread had never been compared filled).
Verdict: NOT passed: participants block, materials strip, «Добавить материалы» and «Написать в поддержку» have no contract.
Remaining besides those: slot end time (API has start only); thread uses the shared chat bubbles (own right, support left) instead of the mock's left rows; composer instead of the «Написать сообщение» row; larger type.
