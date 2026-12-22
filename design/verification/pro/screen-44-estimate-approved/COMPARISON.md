# Screen 44 - dedicated estimate screen
Reference as listed in the plan; capture `capture estimate detail 43 44 45` (pro44d), 450x800 headless render, light only (not device/DEV).
Round 1 (before): GAP - state existed only as a section of the job details (see compare-round1-before.png).
Round 2 (after): new EstimateDetailScreen opened from the estimate tile (Открыть смету): status banner, order row, estimate title/note, Состав сметы grouped Работы/Материалы with line qty x price = sum and subtotals, total, and Отменить смету for a pending estimate (existing withdraw).
Kept deviations: no 'Согласовано' time or client card (not in the API; client name is hidden by rule); no 'Смета подтверждена' footer button; estimate number absent.
Status DESIGN_LOCAL_VERIFIED (two compare rounds with real delta, but kept deviations below remain).
