import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../admin/admin_api.dart';
import '../localization/admin_strings.dart';
import '../paged_view.dart';
import '../strings.dart' show formatWhen;
import 'admin_parts.dart';
import 'configuration_log_view.dart';

const auditActions = [
  'operator.invited',
  'operator.role_changed',
  'operator.deactivated',
  'operator.activated',
  'operator.exported',
  'client.viewed',
  'client.orders_viewed',
  'client.addresses_viewed',
  'client.feedback_viewed',
  'client.blocked',
  'client.unblocked',
  'client.appeal_accepted',
  'client.appeal_rejected',
];

typedef AuditFilters = ({String? action, String actor, String target, DateTime? from, DateTime? to});

const _none = (action: null, actor: '', target: '', from: null, to: null);

/// Audit log tab (107): filters (action, actor, object id, date range) + server pagination, newest first.
class AuditView extends StatefulWidget {
  const AuditView({super.key, required this.api});
  final AdminApi api;

  @override
  State<AuditView> createState() => _AuditViewState();
}

class _AuditViewState extends State<AuditView> {
  AuditFilters _applied = _none;
  AuditFilters _draft = _none;

  /// Second history: settings, catalogue and moderation changes, which the server keeps separately.
  bool _changes = false;
  final _actor = TextEditingController();
  final _target = TextEditingController();

  @override
  void dispose() {
    _actor.dispose();
    _target.dispose();
    super.dispose();
  }

  void _apply() => setState(() => _applied = _draft = (
    action: _draft.action,
    actor: _actor.text.trim(),
    target: _target.text.trim(),
    from: _draft.from,
    to: _draft.to,
  ));

  void _reset() {
    _actor.clear();
    _target.clear();
    setState(() => _applied = _draft = _none);
  }

  Future<void> _pick(bool from) async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: (from ? _draft.from : _draft.to) ?? now,
      firstDate: DateTime(2026),
      lastDate: now.add(const Duration(days: 1)),
    );
    if (d == null || !mounted) return;
    setState(() => _draft = (
      action: _draft.action,
      actor: _draft.actor,
      target: _draft.target,
      from: from ? d : _draft.from,
      to: from ? _draft.to : DateTime(d.year, d.month, d.day, 23, 59, 59),
    ));
  }

  Future<({int total, List<AuditEntry> items})> _fetch(int offset, int limit) => widget.api.auditLog(
    action: _applied.action,
    actor: _applied.actor,
    targetId: _applied.target,
    from: _applied.from,
    to: _applied.to,
    limit: limit,
    offset: offset,
  );

  String _date(DateTime? d) => d == null ? '—' : '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

  @override
  Widget build(BuildContext context) {
    final s = AdminStrings.of(context);
    final mode = Padding(
      padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
      child: SegmentedButton<bool>(
        key: const Key('audit-mode'),
        segments: [
          ButtonSegment(value: false, label: Text(s['adAuditAccess'])),
          ButtonSegment(value: true, label: Text(s['adAuditChanges'])),
        ],
        selected: {_changes},
        onSelectionChanged: (v) => setState(() => _changes = v.first),
      ),
    );
    // The switch stays outside the paged list, so it survives a failed request.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        mode,
        Expanded(child: _changes ? ConfigurationLogView(api: widget.api) : _access(context, s)),
      ],
    );
  }

  Widget _access(BuildContext context, AdminStrings s) {
    return PagedView<AuditEntry>(
      key: ValueKey(_applied),
      fetch: _fetch,
      emptyText: s['adAuditEmpty'],
      header: _filters(s),
      itemBuilder: (context, e) => _card(context, s, e),
      bodyBuilder: (context, items) => LayoutBuilder(
        builder: (context, box) => box.maxWidth >= 760
            ? _table(context, s, items)
            : Column(
                children: [
                  for (final e in items)
                    Padding(padding: const EdgeInsets.only(bottom: ZSpace.sm), child: _card(context, s, e)),
                ],
              ),
      ),
    );
  }

  Widget _filters(AdminStrings s) => Padding(
    padding: const EdgeInsets.only(bottom: ZSpace.md),
    child: Wrap(
      spacing: ZSpace.sm,
      runSpacing: ZSpace.sm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        FilterDrop(
          key: const Key('audit-filter-action'),
          label: s['adFilterAction'],
          allLabel: s['adAllActions'],
          value: _draft.action,
          width: 230,
          values: {for (final a in auditActions) a: s.action(a)},
          onChanged: (v) => setState(() => _draft = (action: v, actor: _draft.actor, target: _draft.target, from: _draft.from, to: _draft.to)),
        ),
        SizedBox(
          width: 200,
          child: TextField(
            key: const Key('audit-filter-actor'),
            controller: _actor,
            maxLength: 128,
            decoration: InputDecoration(labelText: s['adFilterActor'], isDense: true, counterText: ''),
          ),
        ),
        SizedBox(
          width: 200,
          child: TextField(
            key: const Key('audit-filter-target'),
            controller: _target,
            maxLength: 128,
            decoration: InputDecoration(labelText: s['adFilterTarget'], isDense: true, counterText: ''),
          ),
        ),
        OutlinedButton.icon(
          key: const Key('audit-filter-from'),
          style: inlineButton,
          onPressed: () => _pick(true),
          icon: const Icon(Icons.calendar_today_outlined, size: 18),
          label: Text('${s['adFilterFrom']}: ${_date(_draft.from)}'),
        ),
        OutlinedButton.icon(
          key: const Key('audit-filter-to'),
          style: inlineButton,
          onPressed: () => _pick(false),
          icon: const Icon(Icons.calendar_today_outlined, size: 18),
          label: Text('${s['adFilterTo']}: ${_date(_draft.to)}'),
        ),
        FilledButton(key: const Key('audit-apply'), style: inlineButton, onPressed: _apply, child: Text(s['adApply'])),
        TextButton(key: const Key('audit-reset'), onPressed: _reset, child: Text(s['adReset'])),
      ],
    ),
  );

  String _targetText(AuditEntry e) => '${e.targetType}: ${shortId(e.targetId)}';

  Widget _card(BuildContext context, AdminStrings s, AuditEntry e) {
    final t = Theme.of(context).textTheme;
    final muted = ZangarColors.of(context).muted;
    return ZCard(
      key: Key('audit-${e.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s.action(e.action), style: t.titleSmall),
          Text(formatWhen(s.lang, e.createdAt.toLocal()), style: t.bodySmall?.copyWith(color: muted)),
          const SizedBox(height: ZSpace.xs),
          Text('${s['adColActor']}: ${shortId(e.actorSubject)} · ${s.role(e.actorRole)}', style: t.bodySmall),
          Text('${s['adColTarget']}: ${_targetText(e)}', style: t.bodySmall),
          if (e.reason != null) Text('${s['adColReason']}: ${e.reason}', style: t.bodySmall),
        ],
      ),
    );
  }

  Widget _table(BuildContext context, AdminStrings s, List<AuditEntry> items) {
    final t = Theme.of(context).textTheme;
    final head = t.labelLarge?.copyWith(fontWeight: FontWeight.w700);
    return ZCard(
      key: const Key('audit-table'),
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: 12),
            child: Row(
              children: [
                Expanded(flex: 18, child: Text(s['adColWhen'], style: head)),
                Expanded(flex: 22, child: Text(s['adColActor'], style: head)),
                Expanded(flex: 24, child: Text(s['adColAction'], style: head)),
                Expanded(flex: 20, child: Text(s['adColTarget'], style: head)),
                Expanded(flex: 16, child: Text(s['adColReason'], style: head)),
              ],
            ),
          ),
          for (final e in items) ...[
            const Divider(height: 1),
            Padding(
              key: Key('audit-${e.id}'),
              padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: 10),
              child: Row(
                children: [
                  Expanded(flex: 18, child: Text(formatWhen(s.lang, e.createdAt.toLocal()), style: t.bodyMedium)),
                  Expanded(
                    flex: 22,
                    child: Text('${shortId(e.actorSubject)}\n${s.role(e.actorRole)}', style: t.bodySmall),
                  ),
                  Expanded(flex: 24, child: Text(s.action(e.action), style: t.bodyMedium)),
                  Expanded(flex: 20, child: Text(_targetText(e), style: t.bodySmall)),
                  Expanded(
                    flex: 16,
                    child: Text(e.reason ?? '—', maxLines: 2, overflow: TextOverflow.ellipsis, style: t.bodySmall),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
