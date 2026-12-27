# Screen 70 - App settings
No dedicated capture: settings are rows in the profile list (Язык, Тема) in the app; reference is a separate settings screen. Status stays AUDITED (not reviewed).

# Inspected (round 1b)
Reference: separate "Настройки приложения" screen: Уведомления row, toggles Геолокация / Фото и камера / Работа в офлайн, Язык, Тема оформления, О приложении (version), Выйти из аккаунта. App folds language, theme, notifications and sign-out into the profile list (language/theme are full screens as in 71/72). Toggles map to OS permissions and a non-existent offline mode, so no fake switches; "О приложении" with version is a candidate (needs a version source). Status stays AUDITED.

# Round 2 (implementation)
New real screen `ProfileAppSettingsScreen` (row `profile-app-settings` in the profile list; existing rows kept). Contains: Уведомления (+ subtitle; opens the push settings screen when available, otherwise the notifications list), Язык, Тема (existing choice screens), О приложении (version from `--dart-define=APP_VERSION`, default 1.1.0; opens the existing about dialog), Выйти из аккаунта (existing sign-out sheet).
Images: `compare-round2-before-tweak.png` (ref | capture | overlay), `compare-round2-after.png`, `after.png`.
Round 2 fix: Язык and Тема split into separate cards as in the reference.
Recorded deviations / honest absence:
- Геолокация and Фото и камера switches omitted: they are OS permissions and no permission plugin (permission_handler) is a dependency of zangar_pro; no fake switches.
- Работа в офлайн omitted: no offline feature/backend.
- Header is the app-wide plain AppBar (same as 71/72), not the green band with status-bar mock (minor, shared theme decision).
- Version has no "(DEV)" suffix (minor; the build-time define carries only the number).
- Sign-out tint is a primary 12 % tint over the page background (minor colour delta).
- Dark / 320 dp / 200 % text: covered by a widget layout test (no overflow); no dark PNG captured.
Status stays AUDITED until the owner confirms the omissions.

## Round 3 (2026-12-24, evidence compare-round3.png: reference | capture | overlay)
Fixed: row heights closer to the mock, «Тема оформления», version shows the build environment («(DEV)») when ZANGAR_ENV is set (not set in the headless capture).
Verdict: NOT passed: «Геолокация», «Фото и камера» and «Работа в офлайн» switches are absent (no permission plugin, no offline mode).
Remaining: «Как в системе» wording; no «ZANGAR Pro» status-bar line.
