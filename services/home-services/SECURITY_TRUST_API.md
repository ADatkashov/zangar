# Security & Trust API (first slice)

Contract of record: `api/openapi.yaml`. Errors are `{"code","message","correlationId","timestamp"}`.
Timestamps are ISO-8601 with the Asia/Almaty offset. Lists are `{"total": n, "items": [...]}` with `limit` (1-100, default 50) and `offset`.

All `/api/v1/control/**` calls need the Control token (role `control`, audience `zangar-control-api`) and an operator permission:
`SECURITY_READ` for GET, `SECURITY_MANAGE` for changes. Today only `super_admin` holds them. Use `GET /api/v1/control/me` to show or hide the section.
Common errors: `401 unauthorized`, `403 forbidden`, `400 validation_failed`.

## Company members (Business app)

`DELETE /api/v1/partner/members/{id}` (role `business`, company permission `MEMBERS_MANAGE`, today OWNER only). `{id}` is the member id from `GET /api/v1/partner/members`. Returns `204`; the member's access ends and the invitations they left pending are revoked (a demotion revokes those the new role could not create). A removed founder can be invited back.

| Status | code |
|---|---|
| 403 | `not_a_partner`, `insufficient_role` |
| 404 | `member_not_found` (also a member of another company) |
| 409 | `self_removal_forbidden`, `last_owner` |

## Summary

`GET /api/v1/control/security/summary?days=30` (1-90)

```json
{"from":"2026-12-01","to":"2026-12-30","totalEvents":12,
 "byType":[{"key":"access_denied","count":7}],
 "bySeverity":[{"key":"MEDIUM","count":9}],
 "byCity":[{"cityId":"…","city":"almaty","count":3},{"cityId":null,"city":null,"count":9}],
 "series":[{"date":"2026-12-01","count":0}],
 "openIncidentsBySeverity":[{"key":"P1","count":1}],
 "openFraudCases":0}
```

`series` has one entry per day, zeros included. "Open" incidents are those not RESOLVED or CLOSED. Most events have no city.

## Events

`GET /api/v1/control/security/events`
Filters: `type`, `severity` (`INFO|LOW|MEDIUM|HIGH`), `result` (`SUCCESS|DENIED`), `actor`, `resourceType`, `resourceId`, `cityId`, `from` (inclusive), `to` (exclusive; ISO instants).
`sort=occurredAt|severity`, `order=asc|desc` (default newest first).

```json
{"id":41,"type":"company_member_removed","occurredAt":"2026-12-29T18:00:00+05:00","actorSubject":"…","actorRole":"business",
 "action":"company.member_remove","resourceType":"partner_member","resourceId":"…","cityId":"…","city":"almaty",
 "correlationId":"…","result":"SUCCESS","reasonCode":null,"severity":"MEDIUM"}
```

Types: `access_denied`, `write_rate_limited` (both at most one row per actor per minute), `session_revoked`, `account_deletion_requested` (also one per actor per minute),
`operator_invited`, `operator_role_changed`, `operator_deactivated`, `operator_activated`, `specialist_verified`, `specialist_unverified`,
`specialist_restricted`, `specialist_unrestricted`, `company_member_removed`, `incident_created`, `incident_changed`,
`fraud_case_opened`, `fraud_case_decided`, `risk_rule_changed`, `booking_refused_by_rule` (one per actor per minute).
`actorRole`: `consumer|business|pro|control|system|unknown`.

## Incidents

`GET …/security/incidents?status=&severity=&category=` (newest first) and `GET …/security/incidents/{id}`.

- status: `OPEN → TRIAGED → CONTAINED → RESOLVED → CLOSED`, one step at a time; `RESOLVED → OPEN` reopens. CLOSED never changes.
- severity: `P0|P1|P2|P3`; category: `ACCESS|ACCOUNT|FRAUD|DATA|AVAILABILITY|OTHER`.

Detail (also the response of every change):

```json
{"incident":{"id":"…","title":"…","category":"DATA","severity":"P1","status":"OPEN","assignee":null,"cityId":null,
             "version":1,"createdBy":"…","createdAt":"…","updatedAt":"…"},
 "timeline":[{"id":1,"kind":"CREATED","from":null,"to":"OPEN","reason":"…","actor":"…","createdAt":"…"}]}
```

Timeline kinds: `CREATED`, `ASSIGNED`, `SEVERITY_CHANGED`, `STATUS_CHANGED`.

| Call | Body |
|---|---|
| `POST …/incidents` (201) | `{"title","category","severity","cityId"?,"reason"}` |
| `PUT …/incidents/{id}/assignment` | `{"assignee":"subject" or null,"reason","version"}` |
| `PUT …/incidents/{id}/severity` | `{"severity","reason","version"}` |
| `POST …/incidents/{id}/status` | `{"status","reason","version"}` |

`title` up to 200 characters, `reason` 1-500 and required. Do not put personal data in either. `version` is the one last read.
Errors: `404 incident_not_found`, `409 version_conflict | invalid_transition | incident_closed`, `422 invalid_assignee` (must be an active operator with `SECURITY_MANAGE`).

## Fraud cases

`GET …/security/fraud-cases?status=OPEN|CONFIRMED|FALSE_POSITIVE&rule=` returns items
`{"id","ruleKey","subjectId","status","createdAt","updatedAt"}`.

`GET …/security/fraud-cases/{id}`:

```json
{"fraudCase":{…},
 "signals":[{"id":3,"ruleKey":"repeated_access_denied","ruleVersion":2,"observed":5,"threshold":3,"windowMinutes":60,
             "explanation":"Rule repeated_access_denied v2: observed 5 within 60 minutes, threshold 3",
             "facts":["2026-12-30T10:00:00Z GET /api/v1/partner/me"],"createdAt":"…"}],
 "history":[{"id":1,"status":"OPEN","reason":"…","actor":"system","createdAt":"…"}]}
```

`POST …/fraud-cases/{id}/decision` `{"decision":"CONFIRMED"|"FALSE_POSITIVE","reason"}` returns the detail.
Errors: `404 case_not_found`, `409 case_decided`. A decision records a judgement only; it restricts nobody. `facts` are
the newest counted occurrences (time and an order, dispute or action reference, at most 20); empty before V124. The
decision reason is kept in the case history only, not in the Control audit log.

## Rules

`GET …/security/rules` (versions in force) and `GET …/security/rules/{key}/history` (newest first):

```json
{"key":"client_booking_burst","version":1,"mode":"MONITOR_ONLY","threshold":8,"windowMinutes":60,
 "reason":"…","changedBy":"system","createdAt":"…","enforceable":true}
```

`PUT …/security/rules/{key}` `{"mode","threshold","windowMinutes","reason","version"}` creates the next version.
`mode`: `DISABLED | MONITOR_ONLY` (signals only) `| MANUAL_REVIEW` (signals and a case, one open per rule and subject) `| ENFORCE` (as `MANUAL_REVIEW`, and the rule's action is refused;
only where `enforceable` is true, otherwise `400 validation_failed`). `threshold` 2-10000, `windowMinutes` 5-43200.
Errors: `404 rule_not_found`, `409 version_conflict`.

| key | counts per subject in the window |
|---|---|
| `client_booking_burst` | bookings created by a client |
| `client_cancellation_burst` | bookings cancelled by the client |
| `repeated_access_denied` | minutes in which the actor was refused (events are bounded to one per minute) |
| `client_dispute_burst` | disputes opened by a client |

`client_booking_burst` in `ENFORCE`: `POST /api/v1/booking-requests` answers `429 booking_limit_reached` while the client
already has `threshold` orders created inside the window. A retry of a created order is not refused.

Evaluation runs every 5 minutes (`zangar.fraud.evaluation-enabled`, `zangar.fraud.evaluation-interval`).
