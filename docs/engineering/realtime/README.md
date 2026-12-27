# Realtime (ADR-021)

```mermaid
sequenceDiagram
    participant A as App A (acts)
    participant S1 as Home Services #1
    participant DB as PostgreSQL
    participant S2 as Home Services #2
    participant B as App B (watches)
    B->>S2: CONNECT (Bearer) + SUBSCRIBE /user/queue/events
    S2-->>B: {topic: session, action: ready}
    B->>S2: GET /api/v1/realtime/events (cursor)
    A->>S1: POST /api/v1/... (REST)
    S1->>DB: business change; trigger inserts realtime_event, pg_notify
    DB-->>DB: COMMIT
    DB-->>S2: NOTIFY zangar_realtime
    S2->>DB: read new events
    S2-->>B: signal (only if B may see it)
    B->>S2: GET the changed thing (REST, normal authorization)
```

```mermaid
flowchart LR
    C[Client] -- wss + REST --> H[Home Services]
    Bz[Business] -- wss + REST --> H
    P[Pro] -- wss + REST --> H
    CM[Control mobile] -- wss + REST --> H
    CW[Control Web] -- wss + cookie --> BFF[Control BFF] -- wss + Bearer --> H
    H --- DB[(PostgreSQL: realtime_event, LISTEN/NOTIFY)]
    H -- FCM --> Push((background push))
```

## Protocol
| Step | Frame / call |
|---|---|
| Connect | `wss://<home-services>/ws`, STOMP `CONNECT` with `Authorization: Bearer <access token>`, heartbeats 10 s |
| Subscribe | `SUBSCRIBE /user/queue/events` (the only allowed destination) |
| Live | `{"topic":"session","action":"ready"}`, then signals |
| Renew | `SEND /app/session.refresh` with the new token (same person, same app) |
| Missed | `GET .../realtime/events?cursor=` returns `events, cursor, reset`; `reset` means re-read everything |

Topics: `order, chat, availability, location, payment, review, application, membership, notification, session`.

## Who receives what
| App | Condition |
|---|---|
| Client | their own orders; their own support requests and read state |
| Business | their company's orders; STAFF only orders of their linked specialist |
| Pro | orders assigned to them, and the one just taken away |
| Control | operator events by ADR-016 permission; never without the control role and audience |

## Adding a new source
Add a trigger on the table in a new migration (see `V83__realtime.sql`), give the event its routing keys, and add a case
to `RealtimeApiTest`. Apps react to the topic; no server publishing code is needed.

## Limits and settings
`zangar.realtime.*`: 500 sessions per instance, 8 per person, 10 s to sign in, 16 KB frames, events kept 24 h, replay of at
most 500 events, poll every 10 s. `ZANGAR_REALTIME_ALLOWED_ORIGINS` is empty: browsers reach the socket only through the BFF.

## Monitoring
Metrics (Prometheus, `/actuator/prometheus`, authenticated): `zangar_realtime_sessions{app}`,
`zangar_realtime_delivered_total{topic}`, `zangar_realtime_delivery_lag_seconds`, `zangar_realtime_rejected_total{reason}`,
`zangar_realtime_errors_total{stage}`, `zangar_realtime_listener_up`, `zangar_realtime_listener_reconnects`.
Alert rules: `services/home-services/monitoring/alerts.yml`. No scraper is deployed yet (see `LAUNCH_BLOCKERS.md`).

## Runbook
| Symptom | Check | Action |
|---|---|---|
| Screens update only every few seconds | `listener_up` 0 while sessions > 0; log `realtime listener unavailable` | Database connection limit (role limit 10) or direct (non-pooler) `DB_URL` |
| Apps reconnect in a loop | `rejected_total{reason}` | `unauthorized`: token or clock; `forbidden`: app and role mismatch; `too_many_sessions`: leak in an app |
| No updates at all | `errors_total{stage="dispatch"}` | Migration V83 and runtime grants applied? (`home-services-db.yml`) |
| Rollback | — | Deploy the previous digest. V83 is additive; old code ignores the new tables and triggers keep writing (purge stops) |

## Idle operator sessions (Control Web)
Reloads started by the channel are sent with `X-Zangar-Background: 1` (`isRealtimeRefresh` in `zangar_realtime`). The BFF
judges them, and socket reconnects, against the last request a person caused, so an unattended console still signs out
after the session timeout.
