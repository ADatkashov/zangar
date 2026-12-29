import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../admin/access.dart' show Perm;
import '../../../admin/access_scope.dart';
import '../../../marketing/ops/automation_api.dart';
import '../../admins/admin_parts.dart' show inlineButton;
import '../../localization/loc.dart';
import '../marketing_format.dart';
import 'ops_dialogs.dart';
import 'ops_load.dart';
import 'ops_widgets.dart';

/// Jobs that exhausted their attempts (no subject identifiers).
class DeadLettersView extends StatelessWidget {
  const DeadLettersView({super.key, required this.api});
  final AutomationApi api;

  Future<void> _requeue(BuildContext context, String jobId, VoidCallback reload) async {
    final l = Loc.of(context);
    final ok = await opsConfirm(context, title: l['mo.dead.requeue'], message: l['mo.dead.requeueBody'], confirmLabel: l['mo.dead.requeue']);
    if (ok == null || !context.mounted) return;
    if (await runOps(context, () => api.requeue(jobId))) reload();
  }

  @override
  Widget build(BuildContext context) => OpsLoad<List<DeadLetter>>(
    prefix: 'dead',
    load: api.deadLetters,
    builder: (context, items, reload) {
      final l = Loc.of(context);
      final write = AccessScope.can(context, Perm.marketingWrite);
      if (items.isEmpty) return OpsEmpty(key: const Key('dead-empty'), title: l['mo.dead.empty']);
      return ListView(padding: const EdgeInsets.all(ZSpace.md), children: [
        OpsTable(
          actionWidth: write ? 150 : 0,
          columns: [
            (title: l['mo.updated'], flex: 18),
            (title: l['mo.dead.subject'], flex: 16),
            (title: l['mo.dead.attempts'], flex: 12),
            (title: l['mo.reason'], flex: 40),
          ],
          rows: [
            for (final d in items)
              (
                key: 'dead-${d.jobId}',
                cells: [
                  Text(d.updatedAt == null ? '—' : dateTime(d.updatedAt!)),
                  Text('${codeLabel(l, 'mo.subject', d.subjectType)} · v${d.version}'),
                  Text('${d.attempts}'),
                  Text(d.reason),
                ],
                action: write
                    ? TextButton(key: Key('dead-requeue-${d.jobId}'), style: inlineButton, onPressed: () => _requeue(context, d.jobId, reload), child: Text(l['mo.dead.requeue']))
                    : null,
                onTap: null,
              ),
          ],
        ),
      ]);
    },
  );
}

/// Internal follow-ups about businesses and specialists.
class FollowupTasksView extends StatefulWidget {
  const FollowupTasksView({super.key, required this.api});
  final AutomationApi api;

  @override
  State<FollowupTasksView> createState() => _FollowupTasksViewState();
}

class _FollowupTasksViewState extends State<FollowupTasksView> {
  String _status = 'open';

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: ZSpace.md),
        child: OpsChips(
          prefix: 'task-st',
          values: {for (final s in const ['open', 'done', 'dismissed']) s: l['mo.task.$s']},
          selected: _status,
          onSelected: (v) => setState(() => _status = v),
        ),
      ),
      Expanded(
        child: OpsLoad<List<FollowupTask>>(
          key: ValueKey(_status),
          prefix: 'task',
          load: () => widget.api.tasks(_status),
          builder: (context, items, reload) {
            if (items.isEmpty) return OpsEmpty(key: const Key('task-empty'), title: l['mo.task.empty']);
            return ListView(padding: const EdgeInsets.all(ZSpace.md), children: [for (final t in items) _card(context, t, reload)]);
          },
        ),
      ),
    ]);
  }

  Widget _card(BuildContext context, FollowupTask task, VoidCallback reload) {
    final l = Loc.of(context);
    final write = AccessScope.can(context, Perm.marketingWrite) && task.status == 'open';
    Widget close(String key, String status, String label) => TextButton(
      key: Key('task-$key-${task.id}'),
      style: inlineButton,
      onPressed: () async {
        if (await runOps(context, () => widget.api.closeTask(task.id, status))) reload();
      },
      child: Text(l[label]),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.sm),
      child: ZCard(
        key: Key('task-${task.id}'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(task.title, style: Theme.of(context).textTheme.titleSmall),
          Text(
            '${codeLabel(l, 'mo.subject', task.subjectType)} ${task.subjectId}${task.createdAt == null ? '' : ' · ${dateTime(task.createdAt!)}'}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (write) Wrap(spacing: ZSpace.xs, children: [close('done', 'done', 'mo.task.markDone'), close('dismiss', 'dismissed', 'mo.task.dismiss')]),
        ]),
      ),
    );
  }
}
