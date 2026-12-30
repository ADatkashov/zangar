import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../marketing/ops/agents_api.dart';
import '../../localization/loc.dart';
import '../marketing_format.dart';
import 'ops_widgets.dart';

ZStatusKind reviewKind(String status) => switch (status) {
  'APPROVED' => ZStatusKind.success,
  'REJECTED' => ZStatusKind.danger,
  'PENDING' => ZStatusKind.pending,
  _ => ZStatusKind.neutral,
};

class AgentTaskCard extends StatelessWidget {
  const AgentTaskCard({super.key, required this.task});
  final AgentTask task;

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final t = Theme.of(context).textTheme;
    final output = task.output;
    final created = task.createdAt;
    return ZCard(
      key: const Key('agent-task'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(spacing: ZSpace.xs, runSpacing: ZSpace.xs, children: [
          ZStatusBadge(
            kind: switch (task.status) { 'SUCCEEDED' => ZStatusKind.success, 'FAILED' => ZStatusKind.danger, _ => ZStatusKind.pending },
            label: codeLabel(l, 'ma.status', task.status),
          ),
          ZStatusBadge(kind: ZStatusKind.neutral, label: l['ma.draft']),
          if (task.mock) ZStatusBadge(key: const Key('agent-mock'), kind: ZStatusKind.pending, label: l['ma.mock']),
          if (task.reviewStatus != 'PENDING' || task.status == 'SUCCEEDED')
            ZStatusBadge(key: const Key('agent-review-status'), kind: reviewKind(task.reviewStatus), label: codeLabel(l, 'ma.review', task.reviewStatus)),
        ]),
        const SizedBox(height: ZSpace.xs),
        Text([codeLabel(l, 'ma.act', task.action), if (created != null) dateTime(created)].join(' · '), style: t.bodySmall),
        SelectableText('ID: ${task.id}', style: t.bodySmall),
        Text('${l['ma.requestedBy']}: ${task.requestedBy}', style: t.bodySmall),
        if (task.reviewedBy != null)
          Text(['${l['ma.reviewedBy']}: ${task.reviewedBy}', if (task.reviewedAt != null) dateTime(task.reviewedAt!)].join(' · '), style: t.bodySmall),
        if (task.reviewNote case final note?) Text(note, style: t.bodySmall),
        if (task.mock) OpsNote(l['ma.mockNote']),
        if (task.requiresApproval && task.reviewStatus == 'PENDING' && task.status == 'SUCCEEDED') OpsNote(l['ma.approvalNote']),
        if (task.injectionSuspected) Text(l['ma.injection'], style: TextStyle(color: Theme.of(context).colorScheme.error)),
        if (task.failureCode != null) Text(codeLabel(l, 'mo.err', task.failureCode!)),
        const SizedBox(height: ZSpace.xs),
        if (output == null) OpsNote(l['ma.noOutput']) else SelectableText(output, key: const Key('agent-output')),
      ]),
    );
  }
}
