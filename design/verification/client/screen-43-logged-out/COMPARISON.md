# Screen 43 — Logged-out screen (ref `11.09.52 (13).jpeg`) — headless render
Correction: an earlier note said this screen was missing. `LoggedOutScreen` already exists and `lib/app.dart` shows it after an explicit logout (`_showLoggedOut`), with «Войти в аккаунт», «Зарегистрироваться» and «Вернуться на главную» (guest Home). Single compare round: composition, hierarchy and CTA order match.
Deviations: block sits lower than the ref; the Almaty skyline photo-art is replaced by a flat token-colour illustration and the logo is the design-system mark (no copied artwork); a cold launch while signed out still lands on Home (guest mode).
Status: VISUAL_VERIFIED (headless).
