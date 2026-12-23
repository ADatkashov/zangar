# Screen 65 - Dispute details
Round 1 audit (capture pro65). Order card with status, reason card, status timeline, messages with composer present. Deviations: no participants block (client name/phone hidden by rule), no dispute materials/photos strip and no Добавить материалы / Написать в поддержку actions (not in the API); messages empty in the fixture; composer button reads Отправить клиенту. Status stays AUDITED.

## Round 2 (evidence compare-round2.png, after-round2*.png)
Deltas fixed: block order now matches the mock (order card, reason, thread, review-status stepper; was status before thread); reason heading is the mock's sentence ("Не устраивает качество работы", per reason code, RU/KK/EN) instead of the single word "Качество". Details extracted into dispute_details_screen.dart.
Kept deviations / absent data: dispute participants (client identity hidden by rule), dispute materials/photos and "Добавить материалы" / "Написать в поддержку" actions (no contract); the order card shows no slot line because ProDispute does not parse `slot` (present in the API, model file outside this task); "Написать сообщение" is the existing inline composer; type scale larger than the mock (global theme).
Checked: 369x800, 320 dp, dark.
