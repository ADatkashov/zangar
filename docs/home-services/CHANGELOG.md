# Home Services changelog (ZANGAR-HOME-SERVICES)

## 2026-12-30, batch 2: photo confirmation
- Confirming an uploaded photo no longer holds a database connection while object storage is read and written (QA-0021, photo part).
  Order, review, support and dispute photos were fixed in parallel by ZANGAR-SRE (#1123); this change adds avatar, work
  and catalogue photos.
- A photo deleted while its confirmation runs leaves no cleaned copy behind.
- An assignment that races a deactivation of the same specialist no longer leaves the order with them.
- A dispute closed through the direct Control endpoint is written to the operator audit log.

## 2026-12-31, review follow-up
- Moving a pending order keeps its full decision window, and the deadline still never passes the visit.
- The service details page hides a service of a switched-off category.

Still open: replaying a create request after the order was moved does not compare the requested time; favourites still list
unapproved or switched-off services; a moved order can keep a specialist whom Control has restricted.

## 2026-12-30, batch 1: order integrity
- A specialist can no longer be given two jobs that overlap in time.
- Moving an order checks the assigned specialist's hours and other jobs; repeating the same move changes nothing.
- Repeating the create request after a move returns the order instead of `idempotency_key_reused`.
- A specialist restricted by Control does not count as staff.
- A late decision is refused and the automatic decline stays saved; the decision deadline never passes the visit time.
- Service rating and review count come only from published reviews; values typed by a partner are ignored.
- Switched-off cities and categories and services not approved by moderation are neither listed nor orderable.
- The company order list cut-off at 200 was fixed in parallel by ZANGAR-BUSINESS (#1107); that implementation is kept.
