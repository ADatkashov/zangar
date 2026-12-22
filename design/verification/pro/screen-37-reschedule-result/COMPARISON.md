# Screen 37 - Reschedule request result
Reference `WhatsApp Image 2026-12-12 at 22.22.34.jpeg`; capture `capture support flows 77 78 79` (pro37), 450x800 headless render.
Round 1: BLOCKER (major). The reference is a dedicated result screen (approved check, "Запрос одобрен", new date/time card, client comment, order link, "Вернуться к заказу"). The app only has the generic support thread ("Обращение": request text, support reply, message box). 
Why not implemented: POST /pro/jobs/{id}/reschedule-request returns a support request only; the company's decision is a free-text support reply. There is no structured decision (approved/rejected) or approved new date/time field, so the reference screen would need invented data. Required backend work (separate small PR): reschedule-request decision state + approved slot in the job/support DTO and OpenAPI, then the Flutter result screen (approved and rejected variants).
Status: BLOCKED_BY_BACKEND; no code change.
