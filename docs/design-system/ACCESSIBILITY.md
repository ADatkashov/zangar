# Accessibility (WCAG 2.2 AA where applicable)

Automated in `packages/zangar_design/test`:
- `contrast_test.dart`: every semantic text/background token pair, light and dark.
- `accessibility_test.dart`: catalog widgets in RU/KK/EN and both themes: 48 dp targets, labelled targets, rendered
  text contrast; no overflow at 320 dp width and 200 % text; Pro and Business accent pairs.

Rules: status is icon plus text, never colour alone; respect reduced motion; reserve 35 % width for translations.

Not covered: screens inside the apps (their own tests only), TalkBack/VoiceOver on devices, web keyboard navigation.
