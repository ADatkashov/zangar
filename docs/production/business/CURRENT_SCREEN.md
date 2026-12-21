# Current screen

**Order 1 — Order detail (in progress)** · reference `design/home-services/business/WhatsApp Image 2026-12-12 at 11.19.34.jpeg`
(README #18; design matrix «23») · `apps/zangar_business/lib/ui/order_screen.dart` + `order_*` widgets · branch `claude/optimistic-johnson-bk85i3`.

Done this session (local harness evidence only): stepper current-step marker, summary card layout (price + pill, round icon, dividers,
«кв.»), lavender comment box, bottom action bar (Перенести | Заменить мастера). Evidence: `design/verification/business/ref18_order_detail_round2_{after.png,cmp.jpg}`
and the section «Order detail» in `design/verification/business/MATRIX.md`.
Not done / honest absences: see that table (no category, chat, executor photo; «Завершить заказ» blocked by D6; header fade).
Status: UI parity improved, still DESIGN_IN_PROGRESS; not DEV_VERIFIED (no CI run / DEV capture yet).

**Next exact action:** after the PR is green, dispatch `dev-app-login-capture.yml` (role business) once an APK run on main exists; then start order 2
(orders list, incoming, accept/decline: README 16, 17, 19, 23) with the same before/after loop.
