# Content library and agent drafts

Module `marketing` (ADR-014), migration V104, Control API; Control screens: Marketing → Content and AI agents → Tasks. **The service never publishes or sends
anything**: there is no provider behind the library, every item answers `externallyPublished: false`, and "scheduled" is a date
on an internal calendar on which nothing happens by itself.

## Items
Types `social_post`, `landing_page`, `email_copy`, `push_copy`, `ad_text`, `seo_aso` (title, description and `keywords`).
Variants `ru`, `kk`, `en`, each with title and text; a draft may hold one, review needs all three. Body limits: push 240, ad 300,
social 2200, SEO/ASO 4000, landing page and e-mail 8000. Optional links: city slugs (checked), service codes (format only),
one campaign (checked).

## Statuses
`draft -> review_required -> approved -> scheduled`; `review_required -> rejected`; any of these `-> archived` (final).
- Every edit saves a new version and returns the item to `draft`; approval and date are dropped.
- Submit, approve, reject and schedule name the version the person read (`409 version_conflict` otherwise).
- Approve needs MARKETING_APPROVE. Refused (`403 self_approval`) for anyone who created, submitted or wrote any version of the
  item, or asked the agent for the draft behind it. This holds whatever `zangar.marketing.four-eyes` is.
- Subjects starting with `agent:` can neither write, decide nor review (`403 agent_not_permitted`).
- The marketing emergency stop refuses scheduling (`409 emergency_stop`); existing dates stay.

## Agent drafts
Tasks and redacted results are stored (`mkt_ai_agent_task`). A person with MARKETING_APPROVE approves or rejects a successful
draft action once; advice actions are not reviewable. The requester may review the agent's draft. An approved draft can be turned
into a library draft once (`POST .../agent-tasks/{id}/content`: type, one language, title, optionally corrected text); that item
then needs its own review by another person.

## Records and retention
Changes add a `control_configuration_event` audit record; library items also keep append-only versions and status history.
Nothing is deleted and there is no automatic retention, as for `mkt_ai_run`; no consumer data is stored. Operators must not put
personal data into content texts: they are not redacted (agent briefs and outputs are).

## API (`/api/v1/control/marketing`)
`GET|POST /content`, `GET|PUT /content/{id}`, `GET /content/{id}/versions|history`,
`POST /content/{id}/submit|approve|reject|schedule|unschedule|archive`, `GET /ai/agent-tasks`, `GET /ai/agent-tasks/{id}`,
`POST /ai/agent-tasks/{id}/approve|reject|content`. Lists are paged (`limit` 1..100, `offset`).

## Store and landing page texts (SEO/ASO)
`GET /content/{id}/check?target=app_store|google_play|landing_page` and `GET /content/export?target=&city=&vertical=`
(MARKETING_READ). Read only: **nothing is published**, a person copies the export into the store console or site. No Control
screen yet.

Writing convention for `seo_aso` (and `landing_page` items for pages): the title is the app name or page title; the **first
paragraph** of the text is the subtitle (App Store), short description (Google Play) or meta description; everything after the
first blank line is the long description; `keywords` as usual.

| Field, characters | App Store | Google Play | Landing page |
|---|---|---|---|
| title | 30 | 30 | 60 |
| first paragraph | 30 | 80 | 160 |
| description | 4000 | 4000 | 8000 |
| keywords | 100 | not used | 500 |

Checks: all of RU, KK and EN present, every field filled and within the limit, no `{PLACEHOLDER}` left, no forbidden claim
(`services/home-services/src/main/resources/marketing/forbidden-claims.txt`; a word filter, not a legal review). The limits are
those recorded in [launch/SEO_ASO.md](launch/SEO_ASO.md) and must be rechecked in the consoles. The App Store has no Kazakh
listing language, so KK texts exported for `app_store` are for in-app and screenshot use.

The export holds approved and scheduled items (at most 500). A city or vertical keeps items naming it (service code
`home_services` or `beauty`) and general items naming none; `verticalEnabled: false` means the vertical is switched off and its
texts must not be published.
