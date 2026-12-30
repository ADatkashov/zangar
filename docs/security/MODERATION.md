# Moderation

Content and account moderation as implemented (code on this checkout, 2026-12-30). Not verified on a deployment. There
is no unified moderation queue across services **[N]** and no written content policy **[N]**.

## What exists

| Object | Status | Who and how |
|---|---|---|
| Review publication, Home Services | IMPLEMENTED | operator with `DISPUTES_RESOLVE` publishes or hides; change history kept |
| Review complaints, Home Services | IMPLEMENTED | the company reports a review of its own order; operator queue and decision |
| Operator reply to a review, Home Services | IMPLEMENTED | `DISPUTES_RESOLVE` |
| Review publication, Beauty | IMPLEMENTED | operator control API |
| Suspension of company, specialist, service, Beauty | IMPLEMENTED | reason required; operator audit log |
| Specialist restriction, Home Services | IMPLEMENTED | `TRUST_PLATFORM.md` |
| Order chat review by operators | IMPLEMENTED | permission `CHAT_REVIEW` |
| Disputes and support threads | IMPLEMENTED | Home Services |
| Company onboarding review | IMPLEMENTED | includes the company logo and details |
| Reports by clients or specialists about content or people | NOT_STARTED | they can open a dispute or support request |
| Automatic text or image screening | NOT_STARTED | |
| Malware scanning of uploads | NOT_STARTED | size and file-type checks only (`THREAT_MODEL.md`) |
| Appeals | NOT_STARTED | |
| Notice to the author when content is hidden | NOT_STARTED | |

## Review complaints

Reasons: `inaccurate`, `abusive`, `extortion`, `not_real`, `not_order`, `other`; priority follows from the reason.
States: new, in work, resolved, rejected. A decision can hide the review. No response-time target or assignment rule
**[N]**.

## Records

Home Services records publication changes in an append-style event table and operator actions in the Control audit and
configuration log. Beauty writes suspensions to its operator audit log. Photos are served by short-lived signed links
from private storage.

## Gaps

- Criteria for hiding a review or suspending an account, approved by the owner.
- A way for consumers and specialists to report content.
- Appeal with a reviewer other than the one who acted.
- One view of actions against the same subject across Home Services and Beauty.
- Removal procedure for unlawful or private content in photos and chats; legal input needed.
- Retention of hidden content (`DATA_PRIVACY.md`).

## Operator guidance until a policy exists

Act on the least content needed, record a short factual reason without personal data, prefer reversible actions
(unpublish, suspend) and escalate possible harm or data exposure as an incident (`INCIDENT_RESPONSE.md`).
