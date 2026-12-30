import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../admin/access.dart' show Perm;
import '../../../admin/access_scope.dart';
import '../../../marketing/ops/agents_api.dart';
import '../../localization/loc.dart';
import '../marketing_format.dart';
import 'agents_view.dart' show agentRole;
import 'ops_form.dart';
import 'ops_load.dart';
import 'ops_widgets.dart';

/// Asks one agent for a draft and shows the answer. Without MARKETING_WRITE the form is absent.
class AgentTaskScreen extends StatefulWidget {
  const AgentTaskScreen({super.key, required this.api, required this.agent});
  final AgentsApi api;
  final Agent agent;

  @override
  State<AgentTaskScreen> createState() => _AgentTaskScreenState();
}

class _AgentTaskScreenState extends State<AgentTaskScreen> {
  final _brief = TextEditingController();
  late String? _action = widget.agent.actions.firstOrNull?.code;
  AgentTask? _task;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _brief.dispose();
    super.dispose();
  }

  /// Runs one call and shows its task or the server's refusal; the earlier result stays on a failure.
  Future<void> _run(Future<AgentTask> Function() call) async {
    final l = Loc.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final task = await call();
      if (mounted) setState(() => _task = task);
    } catch (e) {
      if (mounted) setState(() => _error = opsFailure(l, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final a = widget.agent;
    final canWrite = AccessScope.can(context, Perm.marketingWrite);
    final ready = !_busy && _action != null && _brief.text.trim().isNotEmpty;
    final task = _task;
    return OpsPage(
      title: a.name,
      body: ListView(key: const Key('agent-scroll'), padding: const EdgeInsets.all(ZSpace.md), children: [
        Text(agentRole(l, a)),
        OpsNote(l['ma.draftOnly']),
        for (final x in a.actions)
          Text('${codeLabel(l, 'ma.act', x.code)} — ${codeLabel(l, 'ma.kind', x.kind)}${x.requiresApproval ? ', ${l['ma.needsApproval']}' : ''}'),
        const SizedBox(height: ZSpace.sm),
        if (!canWrite)
          OpsNote(l['ma.readOnly'])
        else ...[
          opsSelect('agent-action', l['ma.action'], _action, {for (final x in a.actions) x.code: codeLabel(l, 'ma.act', x.code)}, (v) => setState(() => _action = v)),
          const SizedBox(height: ZSpace.sm),
          TextField(
            key: const Key('agent-brief'),
            controller: _brief,
            minLines: 3,
            maxLines: 8,
            maxLength: agentBriefLimit,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(labelText: l['ma.brief'], helperText: l['ma.briefHint'], helperMaxLines: 3),
          ),
          FilledButton(
            key: const Key('agent-submit'),
            onPressed: ready ? () => _run(() => widget.api.submit(a.id, _action!, _brief.text.trim())) : null,
            child: Text(l['ma.submit']),
          ),
        ],
        if (_busy) const Padding(padding: EdgeInsets.only(top: ZSpace.sm), child: ZSkeleton(height: 56)),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: ZSpace.sm),
            child: Semantics(liveRegion: true, child: Text(_error!, key: const Key('agent-error'), style: TextStyle(color: Theme.of(context).colorScheme.error))),
          ),
        if (task != null) ...[
          const SizedBox(height: ZSpace.md),
          AgentTaskCard(task: task),
          TextButton.icon(
            key: const Key('agent-reload'),
            onPressed: _busy ? null : () => _run(() => widget.api.task(task.id)),
            icon: const Icon(Icons.refresh),
            label: Text(l['ma.reload']),
          ),
        ],
      ]),
    );
  }
}

/// A task read back by its id.
class AgentTaskLookupScreen extends StatelessWidget {
  const AgentTaskLookupScreen({super.key, required this.api, required this.id});
  final AgentsApi api;
  final String id;

  @override
  Widget build(BuildContext context) => OpsPage(
    title: Loc.of(context)['ma.result'],
    body: OpsLoad<AgentTask>(
      prefix: 'agent-task',
      load: () => api.task(id),
      builder: (context, task, _) => ListView(padding: const EdgeInsets.all(ZSpace.md), children: [AgentTaskCard(task: task)]),
    ),
  );
}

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
        ]),
        const SizedBox(height: ZSpace.xs),
        Text([codeLabel(l, 'ma.act', task.action), if (created != null) dateTime(created)].join(' · '), style: t.bodySmall),
        SelectableText('ID: ${task.id}', style: t.bodySmall),
        if (task.mock) OpsNote(l['ma.mockNote']),
        if (task.requiresApproval) OpsNote(l['ma.approvalNote']),
        if (task.injectionSuspected) Text(l['ma.injection'], style: TextStyle(color: Theme.of(context).colorScheme.error)),
        if (task.failureCode != null) Text(codeLabel(l, 'mo.err', task.failureCode!)),
        const SizedBox(height: ZSpace.xs),
        if (output == null) OpsNote(l['ma.noOutput']) else SelectableText(output, key: const Key('agent-output')),
      ]),
    );
  }
}
