# Home Services changelog (ZANGAR-HOME-SERVICES)

## 2026-12-30, batch 1: order integrity
- A specialist can no longer be given two jobs that overlap in time.
- Moving an order checks the assigned specialist's hours and other jobs; repeating the same move changes nothing.
- Repeating the create request after a move returns the order instead of `idempotency_key_reused`.
- A specialist restricted by Control does not count as staff.
- A late decision is refused and the automatic decline stays saved; the decision deadline never passes the visit time.
- Service rating and review count come only from published reviews; values typed by a partner are ignored.
- Switched-off cities and categories and services not approved by moderation are neither listed nor orderable.
- A company's order list keeps open orders when it holds more than 200.
