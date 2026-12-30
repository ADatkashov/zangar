import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../marketing/ops/agents_api.dart';
import '../../../marketing/ops/marketing_ops.dart';
import '../../localization/loc.dart';
import '../../orders_pager.dart';
import '../marketing_format.dart';
import 'agent_task_card.dart';
import 'agent_task_detail_screen.dart';
import 'ops_load.dart';
import 'ops_widgets.dart';

/// Stored agent tasks, newest first, with server filters and paging.
class AgentTasksView extends StatefulWidget {
  const AgentTasksView({super.key, required this.ops});
  final MarketingOps ops;

  @override
  State<AgentTasksView> createState() => _AgentTasksViewState();
}

class _AgentTasksViewState extends State<AgentTasksView> {
  String _status = '';
  String _review = '';
  int _page = 0;
  int _size = 25;

  void _refilter(VoidCallback change) => setState(() {
    change();
    _page = 0;
  });

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    return ListView(key: const Key('tasks-scroll'), padding: const EdgeInsets.all(ZSpace.md), children: [
      OpsNote(l['ma.draftOnly']),
      OpsChips(
        prefix: 'task-review',
        values: {'': l['mo.all'], for (final s in agentReviewStatuses) s: codeLabel(l, 'ma.review', s)},
        selected: _review,
        onSelected: (v) => _refilter(() => _review = v),
      ),
      const SizedBox(height: ZSpace.xs),
      OpsChips(
        prefix: 'task-status',
        values: {'': l['mo.all'], for (final s in agentTaskStatuses) s: codeLabel(l, 'ma.status', s)},
        selected: _status,
        onSelected: (v) => _refilter(() => _status = v),
      ),
      const SizedBox(height: ZSpace.sm),
      OpsLoad<({int total, List<AgentTask> items})>(
        key: ValueKey('$_status|$_review|$_page|$_size'),
        prefix: 'tasks',
        compact: true,
        load: () => widget.ops.agents.tasks(status: _status, reviewStatus: _review, offset: _page * _size, limit: _size),
        builder: (context, d, reload) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          if (d.items.isEmpty) OpsEmpty(key: const Key('tasks-empty'), title: l['ma.noTasks']) else _table(context, d.items, reload),
          OrdersPager(total: d.total, page: _page, size: _size, onPage: (n) => setState(() => _page = n), onSize: (n) => _refilter(() => _size = n)),
        ]),
      ),
    ]);
  }

  Widget _table(BuildContext context, List<AgentTask> items, VoidCallback reload) {
    final l = Loc.of(context);
    return OpsTable(
      columns: [
        (title: l['ma.action'], flex: 30),
        (title: l['ma.agent'], flex: 16),
        (title: l['mo.status'], flex: 16),
        (title: l['ma.reviewTitle'], flex: 20),
        (title: l['ma.created'], flex: 18),
      ],
      rows: [
        for (final t in items)
          (
            key: 'task-${t.id}',
            cells: [
              Text(codeLabel(l, 'ma.act', t.action), style: Theme.of(context).textTheme.titleSmall),
              Text(t.agent),
              Text(codeLabel(l, 'ma.status', t.status)),
              ZStatusBadge(kind: reviewKind(t.reviewStatus), label: codeLabel(l, 'ma.review', t.reviewStatus)),
              Text(t.createdAt == null ? '—' : dateTime(t.createdAt!)),
            ],
            action: null,
            onTap: () async {
              await Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (_) => AgentTaskDetailScreen(ops: widget.ops, id: t.id)));
              reload();
            },
          ),
      ],
    );
  }
}
