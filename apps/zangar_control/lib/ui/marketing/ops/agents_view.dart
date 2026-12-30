import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../marketing/ops/agents_api.dart';
import '../../localization/loc.dart';
import '../marketing_format.dart';
import 'agent_task_screen.dart';
import 'ops_load.dart';
import 'ops_widgets.dart';

/// The fixed agent registry. An agent only produces a text draft; nothing is applied, published, sent or spent.
class AgentsView extends StatefulWidget {
  const AgentsView({super.key, required this.api});
  final AgentsApi api;

  @override
  State<AgentsView> createState() => _AgentsViewState();
}

class _AgentsViewState extends State<AgentsView> {
  final _taskId = TextEditingController();

  @override
  void dispose() {
    _taskId.dispose();
    super.dispose();
  }

  void _push(Widget page) => Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (_) => page));

  void _openTask() {
    final id = _taskId.text.trim();
    if (id.isNotEmpty) _push(AgentTaskLookupScreen(api: widget.api, id: id));
  }

  @override
  Widget build(BuildContext context) => OpsLoad<List<Agent>>(
    prefix: 'agents',
    load: widget.api.agents,
    builder: (context, agents, _) {
      final l = Loc.of(context);
      return ListView(key: const Key('agents-scroll'), padding: const EdgeInsets.all(ZSpace.md), children: [
        OpsNote(l['ma.draftOnly']),
        TextField(
          key: const Key('agents-task-id'),
          controller: _taskId,
          onSubmitted: (_) => _openTask(),
          decoration: InputDecoration(
            isDense: true,
            labelText: l['ma.openById'],
            suffixIcon: IconButton(key: const Key('agents-task-open'), tooltip: l['ma.open'], onPressed: _openTask, icon: const Icon(Icons.search)),
          ),
        ),
        const SizedBox(height: ZSpace.sm),
        if (agents.isEmpty) OpsEmpty(key: const Key('agents-empty'), title: l['ma.noAgents']),
        for (final a in agents)
          Padding(
            padding: const EdgeInsets.only(bottom: ZSpace.sm),
            child: ZCard(
              key: Key('agent-${a.id}'),
              onTap: () => _push(AgentTaskScreen(api: widget.api, agent: a)),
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

/// The agent's purpose: translated for the registry Control knows, else the server's text.
String agentRole(Loc l, Agent a) {
  final key = 'ma.role.${a.id}';
  final text = l[key];
  return text == key ? a.role : text;
}
