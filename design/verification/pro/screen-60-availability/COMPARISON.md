# Screen 60 - Availability management
Round 1 audit (no code change). Reference has the availability toggle plus work-day chips, work intervals, exceptions and minimum notice. The app screen is the availability toggle only (API supports just available yes/no); days/intervals are company-owned and read-only by rule, exceptions/min-notice are not in the API. GAP major: honest absence, no fake controls. Status stays AUDITED.

## Round 2 (re-inspected, no code change)
Reference has working-day chips, work intervals, exceptions and minimum-notice rows plus Сохранить изменения. The API supports only the availability on/off toggle (company owns the schedule per the reference's own copy), so the app shows the toggle card with an info note and Сохранить; headers/titles differ (Доступность vs Управление доступностью, brand header kept). Adding day/interval editors would be fake controls, so they stay absent until the API exists. Status stays AUDITED (BLOCKED_BY_BACKEND for the editors).
