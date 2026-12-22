# Screen 29 — Edit profile (ref `11.09.50 (6).jpeg`) — headless render
Single round; composition matches (header card, «Личные данные», «Безопасность», «Прочее», «Сохранить изменения»). Rows are taller than the ref (shared row scale) — minor.
Honest absences: «Пароль» row (password grant is forbidden by ADR — passwordless Keycloak OTP/passkey), «Вход по номеру» row (the phone is the account id, not editable here), «Уведомления» push/email/SMS toggles (no notification-preference API; toggles would be dead), card photo/camera badge and green verified tick (no upload/verification contract), «1 адрес / •••• 4587» row values (real count shown; card digits are not stored — mock provider only).
Navigation: unsaved-changes guard on Back — OPEN item (listed in NEXT_TASK).
Status: VISUAL_VERIFIED (headless).
