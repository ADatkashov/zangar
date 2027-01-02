import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../admin/access_scope.dart';
import '../../security_trust/trust_api.dart';
import '../../security_trust/trust_models.dart';
import '../admins/admin_parts.dart';
import 'trust_dialog.dart';
import 'trust_parts.dart';
import 'trust_strings.dart';

/// One incident with its timeline. Changes carry the version that was read, so a stale screen is refused.
class IncidentDetailPage extends StatefulWidget {
  const IncidentDetailPage({super.key, required this.api, required this.id, required this.canManage, required this.assignees});
  final TrustApi api;
  final String id;
  final bool canManage;
  final Assignees assignees;

  @override
  State<IncidentDetailPage> createState() => _IncidentDetailPageState();
}

class _IncidentDetailPageState extends State<IncidentDetailPage> {
  int _version = 0;
  bool _busy = false;
  Map<String, String> _names = const {};

  @override
  void initState() {
    super.initState();
    _loadNames();
  }

  Future<void> _loadNames() async {
    final names = await widget.assignees();
    if (mounted) setState(() => _names = names);
  }

  Future<void> _change(Future<Object?> Function(String reason) send, String? reason) async {
    if (reason == null || !mounted) return;
    setState(() => _busy = true);
    final reload = await runTrustChange(context, () => send(reason));
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (reload) _version++;
    });
  }

  String _who(String? subject) {
    final s = TrustStrings.of(context);
    if (subject == null || subject.isEmpty) return s['unassigned'];
    final name = _names[subject] ?? shortId(subject);
    return subject == AccessScope.subject(context) ? '$name (${s['me']})' : name;
  }

  Future<void> _assign(Incident i) async {
    final s = TrustStrings.of(context);
    final me = AccessScope.subject(context);
    final choices = <String, String>{
      '': s['unassigned'],
      ?me: _who(me),
      for (final e in _names.entries)
        if (e.key != me) e.key: e.value,
    };
    // The current assignee may be missing from the list (no longer an admin, names not loaded). Keep them selected,
    // so that applying without a choice can never take the incident away from them.
    final current = i.assignee;
    if (current != null) choices.putIfAbsent(current, () => _who(current));
    var chosen = current ?? '';
    final reason = await showTrustDialog(
      context,
      title: s['assign'],
      confirm: s['apply'],
      valid: () => chosen != (i.assignee ?? ''),
      fields: (refresh) => [
        CodeField(
          key: const Key('incident-assignee'),
          label: s['assignee'],
          value: chosen,
          labels: choices,
          onChanged: (v) => refresh(() => chosen = v),
        ),
      ],
    );
    await _change(
      (r) => widget.api.assignIncident(i.id, assignee: chosen.isEmpty ? null : chosen, reason: r, version: i.version),
      reason,
    );
  }

  /// Severity and status share the same shape: pick a code, give a reason.
  Future<void> _choose(
    String title,
    String label,
    List<String> codes,
    Future<Object?> Function(String code, String reason) send,
  ) async {
    final s = TrustStrings.of(context);
    var chosen = codes.first;
    final reason = await showTrustDialog(
      context,
      title: title,
      confirm: s['apply'],
      fields: (refresh) => [
        CodeField(
          key: const Key('incident-choice'),
          label: label,
          value: chosen,
          labels: s.options(codes),
          onChanged: (v) => refresh(() => chosen = v),
        ),
      ],
    );
    await _change((r) => send(chosen, r), reason);
  }

  Widget _actions(TrustStrings s, Incident i) {
    if (i.closed) return Text(s['incClosed'], key: const Key('incident-closed'));
    Widget button(String id, String label, IconData icon, VoidCallback onPressed) => OutlinedButton.icon(
      key: Key('incident-$id'),
      style: inlineButton,
      onPressed: _busy ? null : onPressed,
      icon: Icon(icon, size: 18),
      label: Text(label),
    );
    return Wrap(
      spacing: ZSpace.sm,
      runSpacing: ZSpace.sm,
      children: [
        button('assign', s['assign'], Icons.person_outline, () => _assign(i)),
        button(
          'severity-change',
          s['changeSeverity'],
          Icons.flag_outlined,
          () => _choose(
            s['changeSeverity'],
            s['newSeverity'],
            [for (final c in incidentSeverities) if (c != i.severity) c],
            (code, r) => widget.api.changeSeverity(i.id, severity: code, reason: r, version: i.version),
          ),
        ),
        button(
          'status-change',
          s['changeStatus'],
          Icons.swap_horiz,
          () => _choose(
            s['changeStatus'],
            s['newStatus'],
            nextIncidentStatuses(i.status),
            (code, r) => widget.api.changeStatus(i.id, status: code, reason: r, version: i.version),
          ),
        ),
      ],
    );
  }

  String _value(TrustStrings s, TimelineEntry e, String? v) => e.kind == 'ASSIGNED' ? _who(v) : (v == null ? '—' : s[v]);

  Widget _entry(TrustStrings s, TimelineEntry e) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.sm),
      child: ZCard(
        key: Key('timeline-${e.id}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(s[e.kind], style: t.titleSmall),
            Text(e.kind == 'CREATED' ? _value(s, e, e.to) : '${_value(s, e, e.from)} → ${_value(s, e, e.to)}'),
            TrustLine(s['when'], trustWhen(s, e.createdAt)),
            TrustLine(s['actorShort'], _who(e.actor)),
            Text(e.reason, style: t.bodyMedium),
          ],
        ),
      ),
    );
  }

  Widget _body(TrustStrings s, IncidentDetail d) {
    final i = d.incident;
    final t = Theme.of(context).textTheme;
    return ListView(
      key: const Key('incident-body'),
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        ZCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(i.title, style: t.titleLarge),
              const SizedBox(height: ZSpace.sm),
              TrustBadges([severityBadge(s, i.severity), statusBadge(s, i.status)]),
              TrustLine(s['category'], s[i.category]),
              TrustLine(s['assignee'], _who(i.assignee)),
              TrustLine(s['createdBy'], _who(i.createdBy)),
              TrustLine(s['created'], trustWhen(s, i.createdAt)),
              TrustLine(s['updated'], trustWhen(s, i.updatedAt)),
              if (widget.canManage) ...[const SizedBox(height: ZSpace.md), _actions(s, i)],
            ],
          ),
        ),
        const SizedBox(height: ZSpace.md),
        Text(s['timeline'], style: t.titleMedium),
        const SizedBox(height: ZSpace.sm),
        for (final e in d.timeline) _entry(s, e),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = TrustStrings.of(context);
    return TrustPageScaffold(
      title: s['incDetail'],
      child: TrustLoader<IncidentDetail>(
        version: _version,
        load: () => widget.api.incident(widget.id),
        builder: (context, data, _) => _body(s, data),
      ),
    );
  }
}
