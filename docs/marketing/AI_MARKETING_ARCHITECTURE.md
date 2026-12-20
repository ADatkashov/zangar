# AI Marketing — architecture (stage 1)

AI is a **logical module inside the Marketing & Growth module** (ADR 014), not a separate service. It is advisory: orders, payments and
promo discounts never call it, and every feature is behind the flag `marketing.ai` (default **off**).

## What exists
| Part | Code | Notes |
|---|---|---|
| Provider gateway | `marketing/ai/AiGateway` | size limit, bounded retry with exponential backoff, circuit breaker, fallback provider; provider text never reaches users |
| Mock provider | `MockAiProvider` | offline, deterministic, `mock=true` on every result and in the API/UI. Only provider until credentials exist |
| Cost maths | `AiBudget` | integer micro-USD, rounds up; limit `0` = no paid AI allowed |
| Autonomy policy | `AutonomyPolicy` | levels 0–4; default 2 (drafts); external ops need level ≥3 + owner switch; autopilot level 4 only with allow-list, expiry, single-change and percent caps; emergency stop denies everything but reads |
| Tool allow-list | `ToolRegistry` | stage 1: `get_marketing_overview` (read), `create_campaign_draft` (draft). No SQL/command tool exists |
| Untrusted content | `InjectionGuard` | wrap + redact (phones, e-mails, token-like secrets) + flag; authority never depends on detection |
| Prompts | `PromptRegistry` | versioned (`marketing_plan` v1); runs store id+version |
| Service/API | `AiMarketingService`, `AiMarketingControlController` | `/api/v1/control/marketing/ai/{settings,usage,plan}` (Control only) |
| Storage | V46: `mkt_ai_setting`, `mkt_ai_run`, `mkt_ai_usage` | usage append-only by trigger; settings DB-constrained (external ops/autopilot impossible below level 3/4) |

## Request flow (`POST …/ai/plan`)
flag on → policy check (DRAFT at current level, emergency stop) → monthly budget → redact + wrap brief → gateway → parse JSON →
validate objective/channel against allow-lists → create **DRAFT** campaign (budget 0, no schedule) through `CampaignService` → record
run + usage → audit. A human must edit, submit, approve and launch it through the existing campaign workflow.

## Not built yet (honest)
Real providers (OpenAI/Gemini/Claude adapters), tool-calling loop, approvals table/Approval Center, creative studio and object storage,
advertising gateways, media buyer, market intelligence, forecasting, CRM/retention, SEO/GEO, Business/Client/Pro AI, internal Ads,
all Flutter UI. See `AI_MARKETING_IMPLEMENTATION_MATRIX.md`.

## Security rules in force
Never send passwords, OTP, tokens, payment details, secrets or other partners' data to a provider (brief is redacted and the only context
is the operator's text). Competitor/web/partner text is data inside `<untrusted>` blocks. Money maths is deterministic backend code.
