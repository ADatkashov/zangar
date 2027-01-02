# Marketing automation: Trigger -> Conditions -> Delay -> Action

Backend only, in `services/home-services` module `marketing` (migration V94). API: `/api/v1/control/marketing/automations/**`
(see `api/openapi.yaml`). Nothing is sent by default.

## Switches (all must allow it)
| Switch | Default | Effect |
|---|---|---|
| flag `marketing.automation` | off | gates `enable` and `run`, and the worker |
| property `zangar.marketing.automation-scheduler-enabled` | unset (off) | creates the worker (`automation-ms` / `automation-initial-ms`, 60 s) |
| scenario `enabled` | off | per scenario |
| emergency stop | off | all scenarios |
| flag `marketing.push` and a configured push provider | off | needed for the push action; otherwise jobs are postponed |

## Lifecycle and permissions
`create` makes draft version 1 -> `publish` (MARKETING_APPROVE) freezes it (a database trigger rejects changes) -> `enable`
(MARKETING_APPROVE). `PUT {id}/draft` edits the draft, or starts the next version after a published one. Already queued jobs
keep the version they were queued with. With `zangar.marketing.four-eyes=true` the draft author cannot publish it.
`disable` and `stop-all` need only MARKETING_WRITE and work with the flag off; `resume-all` needs MARKETING_APPROVE. Stops take
effect before the next job; a message already handed to the provider cannot be recalled. Reads need MARKETING_READ; draft,
preview, dry-run, run, requeue and task closing need MARKETING_WRITE. Every change and manual request is audited.

## Definition
```json
{"trigger": "inactive_customer", "inactiveDays": 45, "maxAgeDays": 30, "delayMinutes": 0,
 "conditions": {"all": [{"field": "orders_completed", "op": "gte", "value": 2}]},
 "action": {"type": "push", "campaignId": "..."}}
```
`maxAgeDays` (1..365, default 30) ignores occurrences older than that when first seen, so enabling a scenario does not sweep
years of history. `delayMinutes` (0..43200) counts from the trigger moment. Before acting, the trigger and conditions are checked
again (`no_longer_applies`).

| Trigger | Data | Moment | Occurrence | Action |
|---|---|---|---|---|
| `consented_no_order` | push consent, no order | consent last changed | once | push |
| `checkout_not_completed` | `order_draft` without a later order for that service | draft saved | per service | push |
| `inactive_customer` | last completed order, no order in progress | that + `inactiveDays` | per last order | push |
| `order_without_review` | completed order, no review | completed | per order | push |
| `business_without_services` | partner without an active service | partner created | once | task |
| `business_without_specialists` | partner without an active specialist | partner created | once | task |
| `specialist_not_activated` | active specialist without linked account | specialist created | once | task |
| `registered_no_order` | **unavailable**: Identity owns registration | | | |
| `beauty_booking_not_completed` | **unavailable**: separate service and database | | | |
| `specialist_consented_no_jobs` | Pro push consent, specialist without a completed job | Pro consent last changed | once | push (Pro campaign) |
| `business_user_without_services` | Business push consent, company without an active service | Business consent last changed | once | push (Business campaign) |

Conditions are a whitelist (no SQL from input). Consumers: the segment fields `orders_completed`, `days_since_last_order`,
`city`. Businesses: `active_services`, `active_specialists`, `completed_orders`. Specialists: `partner_active_services`,
`partner_completed_orders`. Operators `eq`, `gte`, `lte` (`city`: `in`); at most 8.

## Actions
**Push** uses the existing marketing push path (`MarketingPushService`): opt-in consent, the customer's quiet hours (Asia/Almaty)
and weekly cap, the `mkt_push_send` ledger. The text is that of an approved push campaign with audience `{"automation": true}`;
such a campaign cannot be broadcast, and it must be ACTIVE when the message goes. Consequence: **one person gets one message per
campaign**, even if a later occurrence matches (`handled`). To write again, publish a new version with a new campaign.

**Task** records an internal follow-up for operators (`/automations/tasks`). Businesses and specialists have no marketing
consent here, so nothing is ever sent to them. Consumer triggers cannot create tasks, so no consumer is shown to operators.

## Execution guarantees
- Unique (scenario, subject, occurrence): at most once, also across versions, repeated and concurrent runs.
- Quiet hours, weekly cap, or delivery unavailable: postponed without using an attempt; dropped as `expired` 14 days after due.
- Provider refusal or an internal error: 5 attempts with backoff (5, 10, 20, 40 minutes), then dead letter (`/dead-letters`,
  requeue). If the process or provider call breaks after the send was claimed, the message is not repeated (`handled`).
- A run queues at most 500 new jobs and processes at most 200. Run history is append-only, counts only, and written only when
  something happened.

## Dry run and preview
`POST {id}/dry-run` (draft, else published) and `POST preview` (unsaved) return counts only: matched now, already queued, with
push consent. Consumer counts below 10 are hidden. Nothing is sent or queued; only the audit record is written. Quiet hours and
caps are not simulated.

## Data
`mkt_automation`, `mkt_automation_version`, `mkt_automation_control`, `mkt_automation_job`, `mkt_automation_run`,
`mkt_followup_task`. Jobs hold pseudonymous ids only; API responses and logs never carry consumer ids. Executing an account
deletion erases the person's jobs.

## Not included
Control UI, client deep links beyond the campaign's, e-mail/SMS actions, DEV rollout (property and flags stay off).
