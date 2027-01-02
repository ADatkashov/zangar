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
| Agent registry (13 agents, allow-lists, autonomy cap, approval flags) | Backend (mock) | `AgentCatalog` (in code); `AgentCatalogTest`, `MarketingAiAgentApiTest`. Advice and drafts only |
| AI Tower port + DEV adapter | Backend (mock) | `AiTowerPort`, `DevAiTowerAdapter`; Designer/Video return text briefs only. Tasks, redacted results, runs and usage are stored (V104); execution is synchronous |
| Agent Control API | Backend (mock) | `…/ai/agents`, `…/ai/agents/{agent}/tasks`, `…/ai/agent-tasks` (paged list) and `/{id}`; Control tab «AI agents» (`marketing_growth_test.dart`, widget tests only) |
| Agent task persistence and approval of agent drafts | Backend (mock) | V104; human approve/reject, one-time conversion to a [library](CONTENT_LIBRARY.md) draft; agents never approve (`MarketingContentApiTest`). Control: AI agents → Tasks (list, approve/reject, turn into content; `marketing_content_test.dart`, widget tests only) |
| Campaign draft assistant | Backend (mock) | endpoint `…/ai/plan` |
| Approval Center / immutable approvals | Backend | V47 + `AiApprovalService`; action `launch_campaign` only; policy re-checked at request/approve/execute; autopilot execution not implemented; no UI |
| Creative Studio / asset storage | Not started | |
| Advertising provider gateway | Backend (mock) | provider port with mock adapters and dry runs, see [MARKETING_IMPLEMENTATION_MATRIX.md](MARKETING_IMPLEMENTATION_MATRIX.md) |
| Media buyer | Not started | |
| AI for market intelligence, forecast, analytics, CRM, SEO/GEO | Not started | the non-AI market records, analytics and partner CRM are in the marketing matrix |
| Business / Client / Pro AI | Not started | |
| Internal ZANGAR Ads | Not started | |
| Control "AI Marketing Center" UI | Partial | agent list, draft task, stored tasks with draft review and conversion; no settings, usage, plan or approvals screens. No owner reference |
| Final independent audit | Not started | |
