# Screen 75 - Active devices
Round 1 audit (capture pro75). The app shows only this device (Текущее) and a note that other devices are managed via ZANGAR Identity; the reference lists other devices with Завершить. GAP major: no sessions API for other devices. Status stays AUDITED.

## Round 2 (fidelity pass, headless 512x768 light; dark/320 checked via shell + layout tests)
Round 2. Before/after: compare-round2-*.png. Reference 75 is the white header variant: fixed with light ProfileGreenScaffold. Remaining GAP by API: other devices with Завершить, last activity and the security tip need a sessions API; only this device is shown, no fake controls. Hint line under the title omitted because the app cannot claim to list all signed-in devices.

## Final pass 2026-12-24: visual comparison NOT PASSED
`compare-final.png` (reference | app, headless capture). Fixed: tinted current-device card with a filled pill on one line; shield note 'Безопасность' with honest text. Remaining: other devices with 'Завершить', model, location, last activity (no sessions API), hint line under the title.
