import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../admin/admin_api.dart';
import '../localization/admin_strings.dart';
import '../localization/settings_v31_loc.dart';
import '../paged_view.dart';
import '../strings.dart' show formatWhen;
import '../settings/v31_parts.dart';
import 'admin_parts.dart' show inlineButton;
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

  /// The rows of the page on screen, for the side panel.
  List<AuditEntry> _rows = const [];
  int? _selected;

  AuditEntry? get _current => _rows.where((e) => e.id == _selected).firstOrNull ?? _rows.firstOrNull;

  /// Loads a page and remembers it for the panel.
  Future<({int total, List<AuditEntry> items})> _page(int offset, int limit) async {
    try {
      final page = await _fetch(offset, limit);
      if (mounted) setState(() => _rows = page.items);
      return page;
    } on Object {
      if (mounted) setState(() => _rows = const []);
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) => v31Scope(_view);

  Widget _view(BuildContext context) {
    final s = AdminStrings.of(context);
    final z = ZV31.of(context);
    // The switch stays outside the paged list, so it survives a failed request.
    return Material(
      color: z.bg,
      child: LayoutBuilder(
        builder: (context, box) {
          final split = !_changes && v31Split(context, box.maxWidth);
          final current = _current;
          final column = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_changes) Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 0), child: _actionMenu(s)),
              Expanded(child: _changes ? ConfigurationLogView(api: widget.api) : _access(context, s, split)),
            ],
          );
          if (!split) return column;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Padding(padding: const EdgeInsets.only(left: 8), child: column),
              ),
              SizedBox(
                width: v31SideWidth,
                child: current == null
                    ? null
                    : Padding(padding: const EdgeInsets.fromLTRB(0, 16, 0, 24), child: _panel(context, s, current)),
              ),
              const SizedBox(width: 24),
            ],
          );
        },
      ),
    );
  }

  Widget _access(BuildContext context, AdminStrings s, bool split) {
    return PagedView<AuditEntry>(
      key: ValueKey(_applied),
      fetch: _page,
      emptyText: s['adAuditEmpty'],
      header: _filters(s),
      itemBuilder: (context, e) => _card(context, s, e),
      bodyBuilder: (context, items) => LayoutBuilder(
        builder: (context, box) => box.maxWidth >= 600
            ? _table(context, s, items, split)
            : Column(
                children: [
                  for (final e in items)
                    Padding(padding: const EdgeInsets.only(bottom: ZSpace.sm), child: _card(context, s, e)),
                ],
              ),
      ),
    );
  }

  void _draftWith({String? action, bool keepAction = true, DateTime? from, DateTime? to}) => setState(
    () => _draft = (
      action: keepAction ? _draft.action : action,
      actor: _draft.actor,
      target: _draft.target,
      from: from ?? _draft.from,
      to: to ?? _draft.to,
    ),
  );

  /// The frames filter by pills; a value that has to be typed is asked in a dialog and applied at once.
  Future<void> _ask(String id, String label, TextEditingController controller, {required int maxLength}) async {
    final find = SettingsV31Strings.of(context)['find'];
    final cancel = AdminStrings.of(context)['adCancel'];
    final before = controller.text;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: TextField(
          key: Key('audit-filter-$id'),
          controller: controller,
          autofocus: true,
          maxLength: maxLength,
          onSubmitted: (_) => Navigator.of(context).pop(true),
          decoration: InputDecoration(labelText: label),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(cancel)),
          FilledButton(
            key: const Key('audit-ask-ok'),
            style: inlineButton,
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(find),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (ok == true) {
      _apply();
    } else {
      controller.text = before;
    }
  }

  static const _changesValue = 'changes';

  /// The frame (127:247364) has one journal: the settings, catalogue and moderation history the server keeps
  /// separately is one more choice of the action filter.
  Widget _actionMenu(AdminStrings s) => KeyedSubtree(
    key: const Key('audit-filter-action'),
    child: V31Menu(
      prefix: 'audit-action',
      label: _changes ? s['adAuditChanges'] : (_draft.action == null ? s['adFilterAction'] : s.action(_draft.action!)),
      options: [
        (null, s['adAllActions']),
        for (final a in auditActions) (a, s.action(a)),
        (_changesValue, s['adAuditChanges']),
      ],
      selected: _changes ? _changesValue : _draft.action,
      onSelected: (v) {
        setState(() => _changes = v == _changesValue);
        if (v != _changesValue) _draftWith(action: v, keepAction: false);
      },
    ),
  );

  Widget _filters(AdminStrings s) {
    final own = SettingsV31Strings.of(context);
    String dated(String label, DateTime? d) => d == null ? label : '$label: ${_date(d)}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          V31Pill(
            key: const Key('audit-pill-actor'),
            label: _applied.actor.isEmpty ? own['user'] : '${own['user']}: ${v31Id(_applied.actor)}',
            selected: _applied.actor.isNotEmpty,
            chevron: true,
            onTap: () => _ask('actor', s['adFilterActor'], _actor, maxLength: 128),
          ),
          _actionMenu(s),
          V31Pill(
            key: const Key('audit-pill-target'),
            label: _applied.target.isEmpty ? own['object'] : '${own['object']}: ${v31Id(_applied.target)}',
            selected: _applied.target.isNotEmpty,
            chevron: true,
            onTap: () => _ask('target', s['adFilterTarget'], _target, maxLength: 128),
          ),
          PopupMenuButton<bool>(
            key: const Key('audit-filter-period'),
            tooltip: own['period'],
            onSelected: _pick,
            itemBuilder: (_) => [
              PopupMenuItem(key: const Key('audit-filter-from'), value: true, child: Text(dated(s['adFilterFrom'], _draft.from))),
              PopupMenuItem(key: const Key('audit-filter-to'), value: false, child: Text(dated(s['adFilterTo'], _draft.to))),
            ],
            child: IgnorePointer(
              child: V31Pill(
                label: _draft.from == null && _draft.to == null
                    ? own['period']
                    : '${_date(_draft.from)} – ${_date(_draft.to)}',
                selected: _draft.from != null || _draft.to != null,
                chevron: true,
              ),
            ),
          ),
          if (_draft != _applied)
            TextButton(key: const Key('audit-apply'), onPressed: _apply, child: Text(s['adApply'])),
          if (_draft != _none || _applied != _none)
            TextButton(key: const Key('audit-reset'), onPressed: _reset, child: Text(s['adReset'])),
        ],
      ),
    );
  }

  String _targetText(AuditEntry e) {
    final id = e.targetId;
    return '${e.targetType} ${id.length > 14 ? '${id.substring(0, 4)}…${id.substring(id.length - 4)}' : id}';
  }

  Widget _card(BuildContext context, AdminStrings s, AuditEntry e) {
    final z = ZV31.of(context);
    final small = ZV31Text.caption.copyWith(color: z.ink);
    return V31Pane(
      key: Key('audit-${e.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s.action(e.action), style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
          Text(formatWhen(s.lang, e.createdAt.toLocal()), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
          const SizedBox(height: ZSpace.xs),
          Text('${s['adColActor']}: ${v31Id(e.actorSubject)} · ${s.role(e.actorRole)}', style: small),
          Text('${s['adColTarget']}: ${_targetText(e)}', style: small),
          if (e.reason != null) Text('${s['adColReason']}: ${e.reason}', style: small),
        ],
      ),
    );
  }

  Widget _table(BuildContext context, AdminStrings s, List<AuditEntry> items, bool split) {
    final current = split ? _current?.id : null;
    return V31Table(
      key: const Key('audit-table'),
      columns: [
        (s['adColWhen'], 18),
        (s['adColActor'], 18),
        (s['adColAction'], 38),
        (s['adColTarget'], 26),
        // The side panel shows the reason; without it the reason keeps its column.
        if (!split) (s['adColReason'], 20),
      ],
      rows: [
        for (final e in items)
          (
            key: Key('audit-${e.id}'),
            selected: e.id == current,
            onTap: split ? () => setState(() => _selected = e.id) : null,
            cells: [
              Text(formatWhen(s.lang, e.createdAt.toLocal())),
              Text(v31Id(e.actorSubject)),
              Text(s.action(e.action)),
              Text(_targetText(e)),
              if (!split) Text(e.reason ?? '—', maxLines: 2, overflow: TextOverflow.ellipsis),
            ],
          ),
      ],
    );
  }

  /// The recorded values as the server sent them.
  static String _state(Map<String, dynamic> values) => [for (final e in values.entries) '${e.key}: ${e.value}'].join('\n');

  Widget _panel(BuildContext context, AdminStrings s, AuditEntry e) {
    final z = ZV31.of(context);
    final own = SettingsV31Strings.of(context);
    return V31Pane(
      key: const Key('audit-panel'),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            V31Heading(s.action(e.action)),
            V31Line(own['who'], v31Id(e.actorSubject)),
            V31Line(own['role'], s.role(e.actorRole)),
            V31Line(own['when'], formatWhen(s.lang, e.createdAt.toLocal())),
            V31Line(own['object'], _targetText(e)),
            if (e.before != null) V31Line(own['before'], _state(e.before!)),
            if (e.after != null) V31Line(own['after'], _state(e.after!)),
            if (e.reason != null) ...[
              const SizedBox(height: 8),
              V31Heading(own['reason']),
              Text(e.reason!, style: ZV31Text.body.copyWith(color: z.inkMuted)),
            ],
          ],
        ),
      ),
    );
  }
}
