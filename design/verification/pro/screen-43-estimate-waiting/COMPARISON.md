# Screen 43 - dedicated estimate screen
Reference as listed in the plan; capture `capture estimate detail 43 44 45` (pro43d), 450x800 headless render, light only (not device/DEV).
Round 1 (before): GAP - state existed only as a section of the job details (see compare-round1-before.png).
Round 2 (after): new EstimateDetailScreen opened from the estimate tile (Открыть смету): status banner, order row, estimate title/note, Состав сметы grouped Работы/Материалы with line qty x price = sum and subtotals, total, and Отменить смету for a pending estimate (existing withdraw).
Kept deviations: no estimate number, sent-time, timeline or items expander (API gives only id/kind/title/amount/note/status/lines); no Редактировать (a pending estimate is withdrawn and a new one created); banner has no clipboard illustration; table rows are two-line rows, not a 4-column table; order row shows the service only and is not a link.
Status DESIGN_LOCAL_VERIFIED (two compare rounds with real delta, but kept deviations below remain).
