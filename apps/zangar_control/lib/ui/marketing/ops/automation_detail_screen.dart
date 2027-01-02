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
import 'automation_form.dart';
import 'ops_dialogs.dart';
import 'ops_load.dart';
import 'ops_widgets.dart';

/// One scenario: versions, counts-only dry run, publish/enable/disable and run history.
class AutomationDetailScreen extends StatefulWidget {
  const AutomationDetailScreen({super.key, required this.ops, required this.id, required this.name});
  final MarketingOps ops;
  final String id;
  final String name;

  @override
  State<AutomationDetailScreen> createState() => _AutomationDetailScreenState();
}

class _AutomationDetailScreenState extends State<AutomationDetailScreen> {
  AutomationApi get _api => widget.ops.automations;

  Future<void> _edit(AutomationDetail d, VoidCallback reload) async {
    final draft = d.versions.where((v) => v.state == 'draft').firstOrNull ?? d.versions.lastOrNull;
    if (draft == null) return;
    final saved = await pushFormPage(context, AutomationForm(ops: widget.ops, source: (id: widget.id, name: d.automation.name, definition: draft.definition)));
    if (saved == true && mounted) reload();
  }

  DryRun? _dry;

  Future<void> _dryRun() async {
    setState(() => _dry = null);
    await runOps(context, () async {
      final result = await _api.dryRun(widget.id);
      if (mounted) setState(() => _dry = result);
    });
  }

  Future<void> _act(String key, Future<void> Function(String) action, VoidCallback reload) async {
    final l = Loc.of(context);
    final ok = await opsConfirm(context, title: l['mo.auto.$key'], message: l['mo.auto.${key}Body'], confirmLabel: l['mo.auto.$key']);
    if (ok == null || !mounted) return;
    if (await runOps(context, () => action(widget.id))) reload();
  }

  @override
  Widget build(BuildContext context) => OpsPage(
    title: widget.name,
    body: OpsLoad<AutomationDetail>(prefix: 'auto-detail', load: () => _api.detail(widget.id), builder: _body),
  );

  Widget _body(BuildContext context, AutomationDetail d, VoidCallback reload) {
    final l = Loc.of(context);
    final a = d.automation;
    final write = AccessScope.can(context, Perm.marketingWrite);
    final approve = AccessScope.can(context, Perm.marketingApprove);
    Widget button(String key, IconData icon, String label, VoidCallback onPressed) =>
        OutlinedButton.icon(key: Key(key), style: inlineButton, onPressed: onPressed, icon: Icon(icon), label: Text(label));
    return ListView(padding: const EdgeInsets.all(ZSpace.md), children: [
      Align(
        alignment: Alignment.centerLeft,
        child: ZStatusBadge(kind: a.enabled ? ZStatusKind.success : ZStatusKind.neutral, label: l[a.enabled ? 'mo.auto.on' : 'mo.auto.off']),
      ),
      const SizedBox(height: ZSpace.sm),
      Wrap(spacing: ZSpace.xs, runSpacing: ZSpace.xs, children: [
        if (write) button('auto-edit', Icons.edit_outlined, l['mk.auto.edit'], () => _edit(d, reload)),
        if (write) button('auto-dry', Icons.visibility_outlined, l['mo.auto.dryRun'], _dryRun),
        if (approve && a.draftVersion != null) button('auto-publish', Icons.publish_outlined, l['mo.auto.publish'], () => _act('publish', _api.publish, reload)),
        if (approve && !a.enabled && a.publishedVersion != null) button('auto-enable', Icons.play_arrow, l['mo.auto.enable'], () => _act('enable', _api.enable, reload)),
        if (write && a.enabled) button('auto-disable', Icons.pause, l['mo.auto.disable'], () => _act('disable', _api.disable, reload)),
      ]),
      if (_dry != null) _dryCard(context, _dry!),
      for (final v in d.versions.reversed) ...[
        OpsTitle('v${v.version} · ${codeLabel(l, 'mo.auto.state', v.state)}${v.publishedAt == null ? '' : ' · ${dateTime(v.publishedAt!)}'}'),
        ZCard(child: _definition(l, v.definition)),
      ],
      OpsTitle(l['mo.auto.runs']),
      if (d.runs.isEmpty) Text(l['mo.auto.noRuns']),
      for (final r in d.runs)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('${r.at == null ? '' : dateTime(r.at!)} · v${r.version}'),
          subtitle: Text([for (final e in r.result.entries) '${codeLabel(l, 'mo.run', e.key)}: ${e.value}'].join(' · ')),
        ),
    ]);
  }

  Widget _dryCard(BuildContext context, DryRun r) {
    final l = Loc.of(context);
    String count(int? v) => v != null ? spaced(v) : (r.belowMinimum ? '< ${r.minimumCohort}' : '—');
    return Padding(
      padding: const EdgeInsets.only(top: ZSpace.sm),
      child: ZCard(
        key: const Key('auto-dry-result'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l['mo.auto.dryTitle'], style: Theme.of(context).textTheme.titleSmall),
          Text('${l['mo.auto.matched']}: ${count(r.matched)}'),
          Text('${l['mo.auto.enrolled']}: ${count(r.alreadyEnrolled)}'),
          if (r.actionType == 'push') Text('${l['mo.auto.consented']}: ${count(r.pushConsented)}'),
          OpsNote(l['mo.auto.dryNote']),
        ]),
      ),
    );
  }

  Widget _definition(Loc l, Map<String, dynamic> def) {
    final action = (def['action'] as Map<String, dynamic>?) ?? const {};
    final conditions = ((def['conditions'] as Map<String, dynamic>?)?['all'] as List<dynamic>?) ?? const [];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('${l['mo.auto.trigger']}: ${codeLabel(l, 'mo.trigger', '${def['trigger']}')}'),
      if (def['inactiveDays'] != null) Text('${l['mo.auto.inactiveDays']}: ${def['inactiveDays']}'),
      Text('${l['mo.auto.delay']}: ${def['delayMinutes'] ?? 0}'),
      Text('${l['mo.auto.conditions']}: ${conditions.isEmpty ? l['mo.none'] : ''}'),
      for (final c in conditions.cast<Map<String, dynamic>>()) Text('  • ${c['field']} ${const {'eq': '=', 'gte': '≥', 'lte': '≤'}[c['op']] ?? c['op']} ${c['value']}'),
      Text('${l['mo.auto.action']}: ${codeLabel(l, 'mo.action', '${action['type']}')}'),
      if (action['taskTitle'] != null) Text('${action['taskTitle']}'),
    ]);
  }
}
