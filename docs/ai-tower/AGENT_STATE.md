# ZANGAR-ORCHESTRATOR state

- Identifier: **ZANGAR-ORCHESTRATOR** (permanent; from the owner's brief of 2026-12-30). Reports start with it.
- Role: technical operation of the agent management platform. No strategic, financial or product authority.
- Branch: `claude/lucid-knuth-r70c5x`.
- Merged: PR #1114 (squash `f1f585e`, 2026-12-31).
- Stage: 1-3 of the brief done for the first increment; 4, 5, 7, 8 partly; see [ACCEPTANCE.md](ACCEPTANCE.md).
- Registered agents: 20. Managed in the pilot: CTO, COO (local, temporary). Existing cloud chats: 15, manual handoff.
  CEO and CPO: not connected.
- Recovery of the existing chats after limit stops: [RECOVERY.md](RECOVERY.md).
- Spending: no new paid resource or API.
- Blockers: none for local work. Owner decisions pending: where the Tower should run permanently (hosting costs money),
  and subscription terms for an always-on fleet (RUNTIME_ADAPTERS.md).
- Next step: security review of this increment, then write-capable runs (ACCEPTANCE.md roadmap).
- Home Services marketing port (from ZANGAR-GROWTH, 2026-12-31): `marketing/ai` has `AiTowerPort`
  (`submit(task)`, `result(taskId)`; text generation only, synchronous mock adapter today). Its agent registry,
  approvals, limits and emergency stop stay in home-services. If `services/ai-tower` becomes its executor, add one
  adapter of that port, off by default. Do not duplicate the marketing registry or approvals without agreement.
