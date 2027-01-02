import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../admin/access.dart' show Perm;
import '../../../admin/access_scope.dart';
import '../../../marketing/ops/automation_api.dart';
import '../../../marketing/ops/marketing_ops.dart';
import '../../admins/admin_parts.dart' show inlineButton;
import '../../form_page.dart';
import '../../localization/loc.dart';
import '../marketing_format.dart';
import 'automation_detail_screen.dart';
import 'automation_form.dart';
import 'automation_queue_views.dart';
import 'ops_dialogs.dart';
import 'ops_load.dart';
import 'ops_widgets.dart';

/// Automation scenarios, dead letters and follow-up tasks.
class AutomationView extends StatefulWidget {
  const AutomationView({super.key, required this.ops});
  final MarketingOps ops;

  @override
  State<AutomationView> createState() => _AutomationViewState();
}

class _AutomationViewState extends State<AutomationView> {
  String _part = 'list';
  AutomationApi get _api => widget.ops.automations;

  Future<void> _create(VoidCallback reload) async {
    if (await pushFormPage(context, AutomationForm(ops: widget.ops)) == true && mounted) reload();
  }

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.xs),
        child: OpsChips(
          prefix: 'auto-part',
          values: {'list': l['mo.auto.scenarios'], 'dead': l['mo.auto.dead'], 'tasks': l['mo.auto.tasks']},
          selected: _part,
          onSelected: (v) => setState(() => _part = v),
        ),
      ),
      Expanded(
        child: switch (_part) {
          'dead' => DeadLettersView(api: _api),
          'tasks' => FollowupTasksView(api: _api),
          _ => OpsLoad<AutomationList>(prefix: 'auto', load: _api.list, builder: _list),
        },
      ),
    ]);
  }

  Widget _list(BuildContext context, AutomationList d, VoidCallback reload) {
    final l = Loc.of(context);
    return ListView(
      key: const Key('auto-scroll'),
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        _StopAll(api: _api, stopped: d.emergencyStop, onDone: reload),
        OpsNote(l['mo.auto.note']),
        if (AccessScope.can(context, Perm.marketingWrite))
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(key: const Key('auto-create'), style: inlineButton, onPressed: () => _create(reload), icon: const Icon(Icons.add), label: Text(l['mk.auto.create'])),
          ),
        if (d.items.isEmpty)
          OpsEmpty(key: const Key('auto-empty'), title: l['mo.auto.empty'])
        else
          OpsTable(
            columns: [
              (title: l['mo.name'], flex: 34),
              (title: l['mo.status'], flex: 16),
              (title: l['mo.auto.published'], flex: 14),
              (title: l['mo.auto.draft'], flex: 14),
              (title: l['mo.updated'], flex: 20),
            ],
            rows: [
              for (final a in d.items)
                (
                  key: 'auto-${a.id}',
                  cells: [
                    Text(a.name, style: Theme.of(context).textTheme.titleSmall),
                    ZStatusBadge(kind: a.enabled ? ZStatusKind.success : ZStatusKind.neutral, label: l[a.enabled ? 'mo.auto.on' : 'mo.auto.off']),
                    Text(a.publishedVersion == null ? '—' : 'v${a.publishedVersion}'),
                    Text(a.draftVersion == null ? '—' : 'v${a.draftVersion}'),
                    Text(a.updatedAt == null ? '—' : dateTime(a.updatedAt!)),
                  ],
                  action: null,
                  onTap: () async {
                    await Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (_) => AutomationDetailScreen(ops: widget.ops, id: a.id, name: a.name)));
                    reload();
                  },
                ),
            ],
          ),
      ],
    );
  }
}

/// Stop or resume of every scenario at once.
class _StopAll extends StatelessWidget {
  const _StopAll({required this.api, required this.stopped, required this.onDone});
  final AutomationApi api;
  final bool stopped;
  final VoidCallback onDone;

  Future<void> _run(BuildContext context) async {
    final l = Loc.of(context);
    final ok = await opsConfirm(
      context,
      title: l[stopped ? 'mo.auto.resumeAll' : 'mo.auto.stopAll'],
      message: l[stopped ? 'mo.auto.resumeBody' : 'mo.auto.stopBody'],
      confirmLabel: l[stopped ? 'mo.auto.resumeAll' : 'mo.auto.stopAll'],
      danger: !stopped,
    );
    if (ok == null || !context.mounted) return;
    if (await runOps(context, stopped ? api.resumeAll : api.stopAll)) onDone();
  }

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final allowed = AccessScope.can(context, stopped ? Perm.marketingApprove : Perm.marketingWrite);
    return Wrap(spacing: ZSpace.sm, runSpacing: ZSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
      if (stopped) ZStatusBadge(key: const Key('auto-stopped'), kind: ZStatusKind.danger, label: l['mo.auto.stopped']),
      if (allowed)
        OutlinedButton.icon(
          key: Key(stopped ? 'auto-resume-all' : 'auto-stop-all'),
          style: inlineButton,
          onPressed: () => _run(context),
          icon: Icon(stopped ? Icons.play_arrow : Icons.stop_circle_outlined),
          label: Text(l[stopped ? 'mo.auto.resumeAll' : 'mo.auto.stopAll']),
        ),
    ]);
  }
}
