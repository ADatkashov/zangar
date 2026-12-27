# ADR-021: Realtime updates over STOMP WebSocket, fed by a PostgreSQL event table

Status: accepted, 2026-12-27 (owner request). Scope: Home Services and the four apps.

## Decision
- Spring WebSocket + STOMP at `/ws` of Home Services. REST stays the only way to read and change data; FCM stays the
  background channel; the existing polling stays as the fallback.
- A message is a **signal** (`id, topic, action, bookingId, targetId, occurredAt`). The app re-reads the data over REST,
  where authorization already lives. No names, addresses, phones or message text travel over the socket.
- Signals are rows of `realtime_event`, written by database triggers inside the business transaction. PostgreSQL delivers
  `NOTIFY` only after commit, to every listening instance. So nothing is published for a rolled-back change, no code path
  can forget to publish, and several instances need no broker.
- Replay after a reconnect: `GET /api/v1/realtime/events?cursor=` (Control: `/api/v1/control/realtime/events`). The cursor
  is the oldest transaction still running (`pg_snapshot_xmin`), so a late commit is never skipped. Clients drop duplicates by id.
- One client destination, `/user/queue/events`. The server decides per signal who may see it, from the token and the
  current membership or operator role (re-resolved every 10 s). Any other SUBSCRIBE or SEND closes the socket.
- The token travels in the STOMP CONNECT frame, never in the URL. The session ends with the token unless renewed by
  `SEND /app/session.refresh`.
- Control Web keeps its token on the server (ADR-007): the BFF relays the socket.
- Specialist location: latest point only, accepted only from the assigned specialist while `en_route`, deleted when the
  trip ends or sharing stops, visible to that order's client, company and Control (`ORDERS_READ`). Sharing is off until
  the specialist switches it on and runs only while the Pro app is open.

## Alternatives
- Redis or RabbitMQ relay: a new paid component; not needed at this scale.
- Publishing from Java services: about forty write paths, several without a domain event; easy to miss one.
- Data in the message: duplicates REST authorization and would leak on any routing mistake.

## Consequences
- One extra database connection per instance while somebody is connected (runtime role limit 10, pool 5). During a rolling
  deploy the new instance may fail to listen and then polls every 10 s until the old one stops.
- While anyone is connected the database is queried at least every 10 s, so Neon does not auto-suspend during use.
- On the Render free plan there is one instance and it sleeps when idle; scale-out is verified by tests, not on DEV.
- A lost `NOTIFY` or listener costs delay only: the poll and the replay read the same table.
