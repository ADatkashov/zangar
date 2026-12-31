# ADR-026: ZANGAR AI Tower, a local agent management platform

Status: accepted for Phase 1 (owner request, 2026-12-30).

## Context
The owner wants one place that manages the real development agents. No such platform existed: `AiTowerPort` belongs to
the product's Marketing module (mock provider, ZANGAR-GROWTH) and is not reused or changed.

## Decision
- A separate service `services/ai-tower` (Java 21, Spring Boot, its own PostgreSQL database), not a module of Control.
  Control operates the product and its Production data; the Tower steers agents that can run code. They must not share
  credentials, users or a network exposure. ZANGAR-CONTROL may later read the Tower API.
- Runtimes pull work by lease from a runner process next to the runtime; the server never executes commands and holds no
  GitHub, cloud or model credentials.
- First runtime: Claude Code headless, read-only tools. Monitoring of GitHub is read-only.
- Internal engineering tool: the Master Strategy's "AI deferred" concerns product AI and is unchanged.
- Loopback only, bearer tokens (owner, runner). Any hosted deployment needs OIDC, TLS, a separate review and a budget
  decision by the owner.

## Paperclip AI
Evaluated from its repository and documentation on 2026-12-30 (MIT; `paperclipai` 2026.1221.0; not installed or run).
Not adopted as the core: its local Claude adapter skips permission checks by default, telemetry is on by default, the
default local mode has no login, several Critical advisories were published in 2026, and subscription usage counts as 0
in its budgets. It stays a candidate optional adapter; revisit with a pinned version, isolation and telemetry off.

## Consequences
- No paid resource. State lives where the owner runs the service.
- Existing cloud chats cannot be attached: no supported remote API for the Tower. They are shown as manual handoff.
