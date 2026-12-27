# Screen 73 - Account security
Round 1 audit (capture pro73). GAP major, by rule: the reference shows Смена пароля, 2FA toggle, biometrics toggle and an active sessions list; the app shows only Управление Passkey and Активные устройства links plus a note that sign-in is the SMS code/Passkey from ZANGAR Identity. No password, 2FA or biometric controls are added (no password auth, Identity is the single auth system). Status stays AUDITED.

## Round 2 (fidelity pass, headless 512x768 light; dark/320 checked via shell + layout tests)
Round 2. Before/after: compare-round2-*.png. Reference 73 uses the white header variant: fixed with ProfileGreenScaffold(light: true) (centered 20 sp title, dark back arrow, no band). Title stays Безопасность аккаунта (reference Безопасность). Remaining GAP by rule: password change, 2FA/biometric toggles, session list and sign-out-everywhere not built (no password auth; Identity is the single auth system).

## Final pass 2026-12-24: visual comparison NOT PASSED
`compare-final.png` (reference | app, headless capture). Fixed: title 'Безопасность'; row subtitles no longer truncated; bare row icons. Remaining: password change, phone confirmation row, 2FA/biometric switches, session list and sign-out-everywhere (no contract fields; sign-in is phone OTP through Identity); no bottom nav on the pushed page.
