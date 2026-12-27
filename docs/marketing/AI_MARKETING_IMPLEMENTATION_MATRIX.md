# AI Marketing — implementation matrix

Statuses are evidence-based. "Backend (mock)" = works end to end against the offline mock provider only; no real model was called.

| Area | Status | Evidence / gap |
|---|---|---|
| Provider gateway (retry, breaker, fallback, size limit) | Done | `AiCoreTest` (CI) |
| Mock provider | Done | labelled `mock` in API |
| Real providers (OpenAI/Gemini/Claude) | Not started | needs owner-supplied key; see MARKETING_PROVIDER_SETUP.md |
| Cost accounting + monthly limit | Backend (mock) | `mkt_ai_usage` append-only; mock cost 0; real price list pending |
| Autonomy levels, emergency stop | Done (policy + settings API) | `AiCoreTest`, `MarketingAiApiTest` |
| Tool registry | Stage 1 (2 tools) | allow-list, role + typed params |
| Prompt versioning | Stage 1 (1 prompt) | `PromptRegistry` |
| Prompt-injection controls | Done (guard + draft-only output) | `AiCoreTest`, `MarketingAiApiTest` |
| Campaign draft assistant | Backend (mock) | endpoint `…/ai/plan` |
| Approval Center / immutable approvals | Backend | V47 + `AiApprovalService`; action `launch_campaign` only; policy re-checked at request/approve/execute; autopilot execution not implemented; no UI |
| Creative Studio / asset storage | Not started | |
| Advertising provider gateway | Not started | |
| Media buyer | Not started | |
| Market intelligence, forecast, analytics, CRM, SEO/GEO | Not started | |
| Business / Client / Pro AI | Not started | |
| Internal ZANGAR Ads | Not started | |
| Control "AI Marketing Center" UI | Not started | design process (AGENTS.md) applies |
| Final independent audit | Not started | |
