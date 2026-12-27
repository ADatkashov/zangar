# Screen 20 — Reschedule (ref `11.09.50.jpeg`) — headless render
Already a full-screen flow like the ref (not a sheet). Rounds: 2 (r0 → r1); secondary button text now ink as in the ref.
Kept deviations (contract/business rules win over the picture): no «Причина переноса» field — the reschedule API takes only the new slot (`rescheduleOrder(id, slot)`), so a reason would be a dead control; no «Мастер подтвердит перенос» note — rescheduling applies immediately in the backend, the note would be untrue; send button stays disabled until a time is picked (ref shows a filled demo state); status badge uses real vocabulary («Ожидает подтверждения»); service photo placeholder.
Status: VISUAL_VERIFIED (headless). Navigation: pushed route, Back pops to history; unsaved-changes warning OPEN.
