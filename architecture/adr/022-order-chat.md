# ADR-022: Private order chat between client and specialist

Status: accepted, 2026-12-27 (owner request). Builds on ADR-021. Replaces the ADR-018 statement that there is no in-order chat.

## Decision
- One thread per order and assigned specialist, stored in PostgreSQL (`order_chat_message`, `order_chat_receipt`, V84).
- Participants: the order's client and the assigned specialist. Writing is possible while the order is `assigned`,
  `accepted`, `en_route`, `arrived` or `in_progress`; afterwards the thread is read only.
- A replaced specialist gets 404. The new one sees only messages held with them; the client keeps the whole history.
- The company has no access. Control reads with `CHAT_REVIEW` (super admin, support), only when a dispute or support
  request names the order, and every read is written to `control_audit_log` (`order.chat_read`).
- Sending is REST with `clientMessageId` (a retry returns the stored message); the socket carries signals only, so
  authorization stays in one place and no text crosses the realtime channel or the logs.
- Order of messages is `seq`, assigned while the order row is locked.
- Signals on topic `chat`, to the two participants only, written by triggers into `realtime_event` in the same
  transaction (the transactional outbox of ADR-021): `message_created`, `message_delivered`, `message_read`,
  `chat_closed`, `chat_access_revoked`. There is no separate unread-count event: `unread` is re-read with the thread
  after `message_created` and `message_read`.
- Push (`order_message`, FCM through `notification_outbox`) goes to the other side only, carries ids and a fixed
  localized text with the order number, never the message.
- Limits: 1000 characters, 20 messages per minute per person and order, 500 messages per order.
- No phone numbers, calls, attachments, presence, groups, editing or deletion.

## Consequences
- Messages are business records like dispute and support threads and stay after account deletion, without profile data.
- Tables are keyed by `booking_id`, so they move with their order when data is split by city.
- Delivery status means the other app fetched the message; there is no device-level receipt while that app is closed.
