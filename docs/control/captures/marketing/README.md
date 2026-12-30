# Marketing operations: captures

Budgets, spend gate, calendar, automations, partner leads and market intelligence in the Control Marketing section.

All data in these pictures is **test data** from `apps/zangar_control/test/support/ops_server.dart` (fake API
responses). They are not DEV or production captures and prove layout only.

There is no owner reference image for these screens (`design/home-services/control` and the implementation matrix
were checked), so they follow the existing Marketing screens. No visual comparison against a reference was made.

Regenerate with `test/marketing_ops_shots_test.dart` (set `ZANGAR_SHOTS`, `ZANGAR_FONTS`, `ZANGAR_DESIGN_FONTS`,
see `test/support/shot.dart`).

## Growth analytics, AI agents, providers

`growth-*.png`, `agents.png`, `agent-result.png`, `providers*.png`, `provider-dry-run.png`: the three tabs added after
the operational ones. **Test data** from the same fake server; cities, agents, providers and figures are invented for
the test. The agent answer and the provider sample figures are mocks and labelled so on screen.

No owner reference exists for these screens, so no visual comparison was made. Regenerate with
`test/marketing_growth_shots_test.dart`.

## Content library and agent tasks

`content-*.png`, `agent-tasks.png`, `agent-task-*.png`, `agent-convert.png`: the Content tab (list, filters, item,
editor, history, empty and server-error states) and the stored agent tasks with review and conversion. **Test data**
from the same fake server; the item, the authors and the agent text are invented for the test.

No owner reference exists for these screens, so no visual comparison was made. Regenerate with
`test/marketing_content_shots_test.dart`.
