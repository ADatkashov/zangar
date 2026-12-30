import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../marketing/ops/agents_api.dart';
import '../../../marketing/ops/marketing_ops.dart';
import '../../localization/loc.dart';
import '../marketing_format.dart';
import 'agent_role.dart';
import 'agent_task_screen.dart';
import 'agent_tasks_view.dart';
import 'ops_load.dart';
import 'ops_widgets.dart';

/// The agent registry and the stored tasks. An agent only produces a text draft; nothing is applied, published, sent or
/// spent.
class AgentsView extends StatefulWidget {
  const AgentsView({super.key, required this.ops});
  final MarketingOps ops;

  @override
  State<AgentsView> createState() => _AgentsViewState();
}

class _AgentsViewState extends State<AgentsView> {
  String _part = 'agents';

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.xs),
        child: OpsChips(
          prefix: 'agents-part',
          values: {'agents': l['ma.partAgents'], 'tasks': l['ma.partTasks']},
          selected: _part,
          onSelected: (v) => setState(() => _part = v),
        ),
      ),
      Expanded(child: _part == 'tasks' ? AgentTasksView(ops: widget.ops) : _registry()),
    ]);
  }

  Widget _registry() => OpsLoad<List<Agent>>(
    prefix: 'agents',
    load: widget.ops.agents.agents,
    builder: (context, agents, _) {
      final l = Loc.of(context);
      return ListView(key: const Key('agents-scroll'), padding: const EdgeInsets.all(ZSpace.md), children: [
        OpsNote(l['ma.draftOnly']),
        if (agents.isEmpty) OpsEmpty(key: const Key('agents-empty'), title: l['ma.noAgents']),
        for (final a in agents)
          Padding(
            padding: const EdgeInsets.only(bottom: ZSpace.sm),
            child: ZCard(
              key: Key('agent-${a.id}'),
              onTap: () => Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (_) => AgentTaskScreen(api: widget.ops.agents, agent: a))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(a.name, style: Theme.of(context).textTheme.titleSmall),
                Text(agentRole(l, a), style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: ZSpace.xs),
                Text(a.actions.map((x) => codeLabel(l, 'ma.act', x.code)).join(' · ')),
                Text('${l['ma.maxAutonomy']}: ${a.maxAutonomy}', style: Theme.of(context).textTheme.bodySmall),
              ]),
            ),
          ),
      ]);
    },
  );
}
