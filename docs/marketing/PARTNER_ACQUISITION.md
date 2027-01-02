# Partner acquisition CRM and market intelligence

Backend of Home Services, module `marketing` (ADR-014), migrations V95 and V116. Control screens: Marketing → Partners.

## Partner leads

`/api/v1/control/marketing/partner-leads` - permission `PARTNER_LEADS` for every read and write (roles `super_admin`,
`marketing_admin`, `marketing_manager`). No other operator role sees a lead or a contact.

| Item | Values |
|---|---|
| Type | company, service_organisation, beauty_salon, individual_specialist |
| Direction | home-services, beauty |
| Source | inbound_request, referral, partner_recommendation, website, event, field_visit, public_business_listing, other |
| Funnel | NEW_LEAD, CONTACTED, INTERESTED, REGISTERED, ONBOARDING, ACTIVE, RETAINED; LOST with a reason |
| Required | city, contact name, phone or e-mail, how the contact was obtained; organisation name except for individuals |

Stage changes: forward to any later stage, one step back to correct a mistake, LOST from any stage, a lost lead
reopens only as NEW_LEAD or CONTACTED. Stage history and contact history are append-only (database triggers) and hold
codes and operator subjects only. A contact log entry records that a contact happened; nothing is sent. There is no bulk
messaging, contact import or scraping.

### Links and suggested stage

A lead can point to one `business_application` and/or `partner` (read only, one lead per record). The suggestion never
changes the manual stage:

| Platform records | Suggested |
|---|---|
| application DRAFT | REGISTERED |
| application SUBMITTED, UNDER_REVIEW, APPROVED or ACTIVE, or a partner, or a first service | ONBOARDING |
| first completed order | ACTIVE |

RETAINED is never suggested: there is no agreed definition. Beauty partner records live in the Beauty service and are
not read, so an unlinked beauty lead reports `beauty_records_live_in_beauty_service`.

### Funnel report

`GET .../partner-leads/funnel` (filters: direction, city, source, entry time). Per stage: current count, number that
reached it (a skipped stage counts as passed; a lost lead counts up to the stage it was lost from) and conversion from
the previous stage (null when that stage is empty). Breakdowns by source and city; lost by reason. Counts only.

### Personal data

- Stored: organisation name, contact name, phone, e-mail, a note on how the contact was obtained, next action.
- Never written to logs, analytics or audit details (audit holds the lead id). The list omits phone and e-mail and there
  is no text search, so contacts do not reach query strings.
- `POST .../{id}/erase` anonymises the lead: all of the above and the links are removed; type, direction, city, source,
  stage and history remain for counting. It cannot be edited afterwards. Database backups keep the old values until
  they expire.
- `retentionUntil` defaults to 12 months, at most 36. `?retentionDue=true` lists expired leads. Automatic erasure by
  this date is **off** until the owner decides the periods: `zangar.marketing.partner-retention-enabled=true`.
- Free-text fields (next action, consent note) must not be used for other people's data or sensitive information.

## Retention of unprocessed leads - PRELIMINARY, pending legal review

The owner set a preliminary period of **90 days**. The final policy follows the legal review; change it by configuration.

"Unprocessed" means: stage `NEW_LEAD`, no contact logged, no other stage in the history (a reopened lead counts as
processed) and no linked application or partner. The age counts from the day the lead was entered.

| Variable | Default | Meaning |
|---|---|---|
| `ZANGAR_PARTNER_LEAD_RETENTION_ENABLED` | `true` | switch of this rule |
| `ZANGAR_PARTNER_LEAD_RETENTION_DAYS` | `90` | 1..1095 |
| `ZANGAR_PARTNER_LEAD_RETENTION_ACTION` | `anonymise` | `anonymise` keeps counting attributes; `delete` removes the lead and its history, so funnel counts drop it |

- Runs hourly, up to 200 leads per run; running twice changes nothing.
- Each removal is one audit record (`system:retention`, `marketing.partner_lead.retention_anonymise|delete`, lead id only).
  The audit record stays after a delete.
- `GET .../partner-leads/retention` and the Control leads tab show the policy, how many are due, the next due date, the
  totals and the last removal.
- Neither action can be undone. Database backups keep the old values until they expire.

## Legal review points (Kazakhstan) - all need a lawyer

Nothing here is legal advice and none of it has been verified by a lawyer. Questions to settle under the Law of the
Republic of Kazakhstan "On personal data and their protection" (No. 94-V) and related rules, in their current wording,
before real leads are entered:

1. Lawful basis for storing a business contact: when consent is required, which form it must take, and whether a
   publicly listed business phone may be used. **Needs a lawyer.**
2. Notice to the contact person (what is stored, why, how to withdraw) and the deadline for giving it. **Needs a lawyer.**
3. Data localisation: whether this database must be located in Kazakhstan, given the current hosting region, and the
   conditions for cross-border transfer. **Needs a lawyer.**
4. Retention periods (90 days for unprocessed leads is preliminary; 12 and 36 months are placeholders) and whether anonymisation as above satisfies destruction
   duties, including backups. **Needs a lawyer.**
5. Data subject requests (access, correction, deletion, withdrawal): response deadlines and evidence. **Needs a lawyer.**
6. Operator duties: a published processing policy, a responsible person, protection measures, access logging (reads of
   contacts are not logged today) and breach notification. **Needs a lawyer.**
7. Rules for first contact by phone, messenger or e-mail, including advertising and communications law. **Needs a lawyer.**

## Market intelligence

`/api/v1/control/marketing/market/{competitors,observations,report}` - `MARKETING_READ` to read, `MARKETING_WRITE` to
edit. No row is seeded.

- Category: feature, tariff, strategy, public_offer, market_fact, opportunity, recommendation.
- Kind: `confirmed_fact`, `assumption`, `recommendation`.
- A confirmed fact needs a source URL and the date retrieved, is entered by a person (`origin=manual`) and is never an
  opportunity or recommendation. The database enforces this as well as the service.
- `origin=ai` marks generated text; it can only be an assumption or recommendation. The origin is declared by the
  operator: the service does not generate or detect AI text.
- The service checks the URL form only; it does not open the source or verify the claim.
- Observations are archived, not deleted; edits overwrite (who and when are kept, earlier text is not).
- Report: a period by date retrieved (or date entered), counts by category and kind, and three separate lists of at
  most 200 entries each (`truncated` says when cut).
- Do not record personal data of competitors' staff.

A lead with a follow-up planned for today or later counts as processed and is not removed by this rule.
