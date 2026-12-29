# Marketing budget policy

All amounts are integer tenge (KZT). The platform spends no money itself: no advertising provider is connected, and recorded
spend is entered by an operator (a provider import may be added later).

## Default: 0 KZT
A budget is a row per scope and calendar month (business time zone Asia/Almaty). **No row means 0.** Out of the box no paid
campaign can start. Scopes: `global`, `channel` (`google_ads`, `meta_ads`, `tiktok_ads`, `influencer`), `city`, `service`
(service direction) and `campaign`. Past months cannot be changed.

## When a paid campaign may be launched or resumed
All of the following, checked in one place (`SpendGate`, called by `CampaignService.act`), so Control actions, the scheduler and
AI approval execution share it:

1. Flag `marketing.ads_paid` is on (default off).
2. The emergency stop is released.
3. The campaign names its cities (otherwise city limits could not apply).
4. The campaign's own budget is above 0 and its all-time recorded spend is below it.
5. For the current month, each applicable limit is above 0 and above the recorded spend: global, the channel, every city,
   every service and the campaign.
6. A holder of `MARKETING_SPEND_CONFIRM` confirmed the current version of the campaign, stating its budget.

A confirmation is bound to a hash of the campaign content (channel, budgets, period, cities, services, audience, creative,
link, funding) and to its last edit. Any edit voids it, also an edit that is later reverted. A copy is a new campaign and needs
its own confirmation.

`GET /api/v1/control/marketing/campaigns/{id}/spend-gate` lists every blocker. A refused launch returns 409 with
`emergency_stop`, `paid_ads_disabled`, `city_required`, `budget_zero`, `budget_exhausted` or `spend_not_confirmed`.

## Permissions
| Action | Permission |
|---|---|
| Read budgets, spend, journal, calendar, stop state | `MARKETING_READ` |
| Set limits, record spend, engage the emergency stop | `MARKETING_BUDGET` |
| Confirm a campaign's spend, release the emergency stop | `MARKETING_SPEND_CONFIRM` |

## Spend journal
Append-only (database trigger and grants). A mistake is fixed by a new entry with `correctsId`; it takes the date, channel,
campaign, city and service of the original, may be negative, and cannot push the original below 0. Every entry needs a source
note. `idempotencyKey` makes retries safe: the same key and entry returns the stored row, a different entry is refused. An entry
of a campaign must name a city and service of that campaign (filled in when there is only one). An entry without a campaign may
omit them; it then counts only against the global and channel limits.

## Plan versus actual, alerts, forecast
`GET /api/v1/control/marketing/budgets?month=YYYY-MM`. Alerts are computed when read: `warning` from 80%, `exceeded` from 100%
(any spend against a 0 limit is exceeded). No notification is sent. Forecast: `actual / elapsed days including today * days in
the month`, only for the current month with recorded spend; otherwise it is absent and the reason is given. It is a straight
line, not a prediction of delivery.

## Emergency stop
One switch. Engaging pauses every `ACTIVE` paid campaign in the same transaction, refuses every campaign launch and resume (paid
or not) and refuses and interrupts marketing push dispatch. Releasing resumes nothing: paused campaigns are resumed one by one
through the gate. Engaging, releasing, limit changes and confirmations are written to the append-only budget journal and the
Control audit trail. This switch is separate from the AI settings' own emergency stop, which only restricts AI actions.

## Limits of this stage
- The gate runs at launch and resume. A campaign already running is not paused when a limit is later lowered, is exhausted by
  recorded spend, when a new month starts without a limit, or when `marketing.ads_paid` is switched off. Alerts show the first
  three; use pause or the emergency stop.
- The daily budget of a campaign is stored but not enforced.
- No provider import: the recorded spend is only as complete as what operators enter.
