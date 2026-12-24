# Client DEV captures, 2026-12-24 (APK run 51512405326, main efff8e16, fixture client)
- Run 51553394666 (`verify_city`), passed: city picker light, switched, dark. Persistence after restart not checked.
- Run 51556731002 (`verify_new_screens`), failed at the dispute-thread step after these were captured: agreement draft and delete-account screen (opened only, nothing submitted).
- Run 51555104571 (same flag) lost the emulator before the SMS step.
- Not captured on DEV: registration (the fixture client already has a name), dispute details.

## Order screens (run 51636478460, `client_tour=orders`, APK run 51631630733), passed
Screens were only opened; nothing was sent, paid or cancelled.
Captured: `client-orders-active`, `client-orders-completed` (+`-dark`), `client-order-history`, `client-reschedule`, `client-cancel`, `client-work-result`, `client-review`, `client-dispute-open`, `client-dispute-details`, `client-payment`.
- No completed order offers estimate approval, so screen 19 stays unseen on DEV.
- `client-payment` shows an earlier successful payment. Finding: order history still offers «Оплатить заказ» on a paid order (the button checks completion and final price, not payment state).
