import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../admin/access.dart';
import '../../admin/admin_api.dart';
import '../../admin/admin_errors.dart';
import '../localization/admin_strings.dart';
import '../paged_view.dart';
import '../strings.dart' show formatWhen;
import 'admin_parts.dart';
import 'operator_dialogs.dart';

/// Operators list (102) with role/status/search filters, role change and (de)activation (104/105 actions).
class OperatorsView extends StatefulWidget {
  const OperatorsView({super.key, required this.access, this.version = 0, this.onChanged});
  final ControlAccess access;

  /// Bumped by the host (after an invite) to reload the current page.
  final int version;
  final VoidCallback? onChanged;

  @override
  State<OperatorsView> createState() => _OperatorsViewState();
}

class _OperatorsViewState extends State<OperatorsView> {
  final _search = TextEditingController();
  Timer? _debounce;
  String _q = '';
  String? _role;
  String? _status; // 'active' | 'inactive' | null
  int _local = 0;
  List<String> _bootstrap = const [];

  AdminApi get _api => widget.access.admin!;
  bool get _manage => widget.access.can(Perm.adminsManage);

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onQuery(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => _q = v.trim());
    });
  }

  Future<({int total, List<Operator> items})> _fetch(int offset, int limit) async {
    final page = await _api.list(
      role: _role,
      active: _status == null ? null : _status == 'active',
      q: _q,
      limit: limit,
      offset: offset,
    );
    _bootstrap = page.bootstrapSubjects;
    return (total: page.total, items: page.items);
  }

  void _toast(String text) => ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _run(Future<Operator> Function() call, String done) async {
    final s = AdminStrings.of(context);
    try {
      await call();
      if (!mounted) return;
      _toast(s[done]);
    } on Object catch (e) {
      if (!mounted) return;
      _toast(s[adminErrorKey(e)]);
    }
    if (mounted) setState(() => _local++);
    widget.onChanged?.call();
  }

  Future<void> _changeRole(Operator op) async {
    final choice = await showRoleDialog(context, op);
    if (choice == null || !mounted) return;
    await _run(() => _api.changeRole(op.subject, choice.role, reason: choice.reason), 'adDoneRole');
  }

  Future<void> _toggle(Operator op) async {
    final s = AdminStrings.of(context);
    final off = op.active;
    final reason = await showReasonDialog(
      context,
      title: s[off ? 'adDeactivate' : 'adActivate'],
      body: s.named(off ? 'adDeactivateAsk' : 'adActivateAsk', op.displayName),
      confirm: s[off ? 'adDeactivate' : 'adActivate'],
    );
    if (reason == null || !mounted) return;
    final r = reason.isEmpty ? null : reason;
    await _run(
      () => off ? _api.deactivate(op.subject, reason: r) : _api.activate(op.subject, reason: r),
      off ? 'adDoneDeactivate' : 'adDoneActivate',
    );
  }

  bool _canAct(Operator op) =>
      _manage && op.subject != widget.access.me?.subject && !_bootstrap.contains(op.subject);

  @override
  Widget build(BuildContext context) {
    final s = AdminStrings.of(context);
    return PagedView<Operator>(
      key: ValueKey('ops|$_q|$_role|$_status'),
      version: widget.version + _local,
      fetch: _fetch,
      emptyText: _q.isNotEmpty || _role != null || _status != null ? s['adEmptyFiltered'] : s['adEmpty'],
      header: _filters(s),
      itemBuilder: (context, op) => _card(context, s, op),
      bodyBuilder: (context, items) => LayoutBuilder(
        builder: (context, box) => box.maxWidth >= 720
            ? _table(context, s, items)
            : Column(
                children: [
                  for (final op in items)
                    Padding(padding: const EdgeInsets.only(bottom: ZSpace.sm), child: _card(context, s, op)),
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
        SizedBox(
          width: 340,
          child: TextField(
            key: const Key('admin-search'),
            controller: _search,
            onChanged: _onQuery,
            maxLength: 128,
            decoration: InputDecoration(
              hintText: s['adSearch'],
              prefixIcon: const Icon(Icons.search),
              isDense: true,
              counterText: '',
            ),
          ),
        ),
        FilterDrop(
          key: const Key('admin-filter-role'),
          label: s['adRole'],
          allLabel: s['adAll'],
          value: _role,
          values: {for (final r in operatorRoles) r: s.role(r)},
          onChanged: (v) => setState(() => _role = v),
        ),
        FilterDrop(
          key: const Key('admin-filter-status'),
          label: s['adStatus'],
          allLabel: s['adAll'],
          value: _status,
          values: {'active': s['adActive'], 'inactive': s['adInactive']},
          onChanged: (v) => setState(() => _status = v),
          width: 170,
        ),
      ],
    ),
  );

  Widget _badge(AdminStrings s, Operator op) =>
      ZStatusBadge(kind: op.active ? ZStatusKind.success : ZStatusKind.neutral, label: s[op.active ? 'adActive' : 'adInactive']);

  Widget _menu(AdminStrings s, Operator op) {
    if (!_canAct(op)) {
      final note = op.subject == widget.access.me?.subject
          ? s['adYou']
          : _bootstrap.contains(op.subject)
          ? s['adBootstrap']
          : null;
      return note == null
          ? const SizedBox.shrink()
          : Text(note, style: Theme.of(context).textTheme.bodySmall, textAlign: TextAlign.end);
    }
    return PopupMenuButton<String>(
      key: Key('op-menu-${op.subject}'),
      tooltip: s['adActions'],
      onSelected: (v) => v == 'role' ? _changeRole(op) : _toggle(op),
      itemBuilder: (_) => [
        PopupMenuItem(key: Key('op-role-${op.subject}'), value: 'role', child: Text(s['adChangeRole'])),
        PopupMenuItem(
          key: Key('op-toggle-${op.subject}'),
          value: 'toggle',
          child: Text(s[op.active ? 'adDeactivate' : 'adActivate']),
        ),
      ],
    );
  }

  Widget _identity(Operator op, TextTheme t) => Row(
    children: [
      InitialsAvatar(name: op.displayName),
      const SizedBox(width: ZSpace.sm),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(op.displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.titleSmall),
            Text(
              shortId(op.subject),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.bodySmall?.copyWith(color: ZangarColors.of(context).muted),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _card(BuildContext context, AdminStrings s, Operator op) {
    final t = Theme.of(context).textTheme;
    return ZCard(
      key: Key('op-${op.subject}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [Expanded(child: _identity(op, t)), _menu(s, op)]),
          const SizedBox(height: ZSpace.sm),
          Wrap(
            spacing: ZSpace.sm,
            runSpacing: ZSpace.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              RolePill(role: op.role),
              _badge(s, op),
              Text(
                '${s['adThAdded']}: ${formatWhen(s.lang, op.createdAt.toLocal())}',
                style: t.bodySmall?.copyWith(color: ZangarColors.of(context).muted),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _table(BuildContext context, AdminStrings s, List<Operator> items) {
    final t = Theme.of(context).textTheme;
    final head = t.labelLarge?.copyWith(fontWeight: FontWeight.w700);
    return ZCard(
      key: const Key('operators-table'),
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: 12),
            child: Row(
              children: [
                Expanded(flex: 34, child: Text(s['adThAdmin'], style: head)),
                Expanded(flex: 24, child: Text(s['adThRole'], style: head)),
                Expanded(flex: 16, child: Text(s['adThStatus'], style: head)),
                Expanded(flex: 18, child: Text(s['adThAdded'], style: head)),
                Expanded(flex: 14, child: Text(s['adThActions'], style: head, textAlign: TextAlign.end)),
              ],
            ),
          ),
          for (final op in items) ...[
            const Divider(height: 1),
            Padding(
              key: Key('op-${op.subject}'),
              padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: 10),
              child: Row(
                children: [
                  Expanded(flex: 34, child: _identity(op, t)),
                  Expanded(flex: 24, child: Align(alignment: Alignment.centerLeft, child: RolePill(role: op.role))),
                  Expanded(flex: 16, child: Align(alignment: Alignment.centerLeft, child: _badge(s, op))),
                  Expanded(flex: 18, child: Text(formatWhen(s.lang, op.createdAt.toLocal()), style: t.bodyMedium)),
                  Expanded(flex: 14, child: Align(alignment: Alignment.centerRight, child: _menu(s, op))),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
