import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../admin/access.dart' show Perm;
import '../../../admin/access_scope.dart';
import '../../../marketing/ops/agents_api.dart';
import '../../../marketing/ops/marketing_ops.dart';
import '../../admins/admin_parts.dart' show inlineButton;
import '../../form_page.dart';
import '../../localization/loc.dart';
import 'agent_convert_form.dart';
import 'agent_task_card.dart';
import 'content_detail_screen.dart';
import 'ops_dialogs.dart';
import 'ops_load.dart';
import 'ops_widgets.dart';

/// One stored task: a person approves or rejects the draft, then may turn an approved one into library content.
class AgentTaskDetailScreen extends StatelessWidget {
  const AgentTaskDetailScreen({super.key, required this.ops, required this.id});
  final MarketingOps ops;
  final String id;

  Future<void> _review(BuildContext context, {required bool approve, required VoidCallback reload}) async {
    final l = Loc.of(context);
    final note = await opsConfirm(
      context,
      title: l[approve ? 'mct.approve' : 'mct.reject'],
      message: l['ma.reviewBody'],
      confirmLabel: l[approve ? 'mct.approve' : 'mct.reject'],
      noteLabel: l['mct.noteOptional'],
    );
    if (note == null || !context.mounted) return;
    await runOps(context, () => ops.agents.review(id, approve: approve, note: note));
    reload();
  }

  void _openContent(BuildContext context, String item) =>
      Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (_) => ContentDetailScreen(ops: ops, id: item)));

  @override
  Widget build(BuildContext context) => OpsPage(
    title: Loc.of(context)['ma.result'],
    body: OpsLoad<AgentTask>(prefix: 'agent-task', load: () => ops.agents.task(id), builder: _body),
  );

  Widget _body(BuildContext context, AgentTask task, VoidCallback reload) {
    final l = Loc.of(context);
    final review = AccessScope.can(context, Perm.marketingApprove) && task.status == 'SUCCEEDED' && task.requiresApproval && task.reviewStatus == 'PENDING';
    final convert = AccessScope.can(context, Perm.marketingWrite) && task.reviewStatus == 'APPROVED' && task.contentItemId == null;
    return ListView(key: const Key('task-scroll'), padding: const EdgeInsets.all(ZSpace.md), children: [
      AgentTaskCard(task: task),
      const SizedBox(height: ZSpace.sm),
      Wrap(spacing: ZSpace.xs, runSpacing: ZSpace.xs, children: [
        if (review) ...[
          FilledButton(key: const Key('task-approve'), style: inlineButton, onPressed: () => _review(context, approve: true, reload: reload), child: Text(l['mct.approve'])),
          OutlinedButton(key: const Key('task-reject'), style: inlineButton, onPressed: () => _review(context, approve: false, reload: reload), child: Text(l['mct.reject'])),
        ],
        if (convert)
          FilledButton(
            key: const Key('task-convert'),
            style: inlineButton,
            onPressed: () async {
              if (await pushFormPage(context, AgentConvertForm(ops: ops, task: task)) == true) reload();
            },
            child: Text(l['ma.toContent']),
          ),
        if (task.contentItemId case final item?)
          OutlinedButton(key: const Key('task-open-content'), style: inlineButton, onPressed: () => _openContent(context, item), child: Text(l['ma.openContent'])),
      ]),
    ]);
  }
}
