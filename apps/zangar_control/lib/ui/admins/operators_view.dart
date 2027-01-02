import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../admin/access.dart';
import '../../admin/admin_api.dart';
import '../../admin/admin_errors.dart';
import '../localization/admin_strings.dart';
import '../paged_view.dart';
import '../localization/settings_v31_loc.dart';
import '../settings/settings_common.dart' show settingsPhone;
import '../settings/v31_parts.dart';
import 'admin_parts.dart' show initialsOf;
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

  /// The rows of the page on screen, for the side panel.
  List<Operator> _rows = const [];
  String? _selected;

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
    try {
      final page = await _api.list(role: _role, active: _status == null ? null : _status == 'active', q: _q, limit: limit, offset: offset);
      _bootstrap = page.bootstrapSubjects;
      if (mounted) setState(() => _rows = page.items);
      return (total: page.total, items: page.items);
    } on Object {
      if (mounted) setState(() => _rows = const []);
      rethrow;
    }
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
    await _run(() => off ? _api.deactivate(op.subject, reason: r) : _api.activate(op.subject, reason: r), off ? 'adDoneDeactivate' : 'adDoneActivate');
  }

  bool _canAct(Operator op) => _manage && op.subject != widget.access.me?.subject && !_bootstrap.contains(op.subject);

  Operator? get _current => _rows.where((op) => op.subject == _selected).firstOrNull ?? _rows.firstOrNull;

  @override
  Widget build(BuildContext context) => v31Scope(_view);

  Widget _view(BuildContext context) {
    final s = AdminStrings.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final split = v31Split(context, box.maxWidth);
        final phone = settingsPhone(context);
        final current = _current;
        final list = PagedView<Operator>(
          key: ValueKey('ops|$_q|$_role|$_status'),
          version: widget.version + _local,
          fetch: _fetch,
          emptyText: _q.isNotEmpty || _role != null || _status != null ? s['adEmptyFiltered'] : s['adEmpty'],
          header: phone ? null : _filters(s),
          sizes: const [10, 20, 50],
          itemBuilder: (context, op) => _card(context, s, op),
          bodyBuilder: (context, items) => LayoutBuilder(
            builder: (context, inner) => phone
                ? Column(children: [for (final op in items) _phoneRow(context, s, op)])
                : inner.maxWidth >= 600
                ? _table(context, s, items, split)
                : Column(
                    children: [
                      for (final op in items)
                        Padding(
                          padding: const EdgeInsets.only(bottom: ZSpace.sm),
                          child: _card(context, s, op),
                        ),
                    ],
                  ),
          ),
        );
        if (!split) return list;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Padding(padding: const EdgeInsets.only(left: 8), child: list),
            ),
            SizedBox(
              width: v31SideWidth,
              child: current == null ? null : Padding(padding: const EdgeInsets.fromLTRB(0, 16, 0, 24), child: _panel(context, s, current)),
            ),
            const SizedBox(width: 24),
          ],
        );
      },
    );
  }

  Widget _filters(AdminStrings s) {
    final search = TextField(
      key: const Key('admin-search'),
      controller: _search,
      onChanged: _onQuery,
      maxLength: 128,
      decoration: InputDecoration(
        hintText: s['adSearch'],
        prefixIcon: const Icon(Icons.search),
        counterText: '',
        filled: true,
        fillColor: ZV31.of(context).surfaceAlt,
        border: const OutlineInputBorder(borderSide: BorderSide.none),
        enabledBorder: const OutlineInputBorder(borderSide: BorderSide.none),
      ),
    );
    final tools = [
      KeyedSubtree(
        key: const Key('admin-filter-role'),
        child: V31Menu(
          prefix: 'admin-role',
          label: _role == null ? s['adRole'] : s.role(_role!),
          options: [(null, s['adAll']), for (final r in operatorRoles) (r, s.role(r))],
          selected: _role,
          onSelected: (v) => setState(() => _role = v),
        ),
      ),
      KeyedSubtree(
        key: const Key('admin-filter-status'),
        child: V31Menu(
          prefix: 'admin-status',
          label: _status == null ? s['adStatus'] : s[_status == 'active' ? 'adActive' : 'adInactive'],
          options: [(null, s['adAll']), ('active', s['adActive']), ('inactive', s['adInactive'])],
          selected: _status,
          onSelected: (v) => setState(() => _status = v),
        ),
      ),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: LayoutBuilder(
        builder: (context, box) => box.maxWidth >= 640
            ? Row(
                spacing: 12,
                children: [
                  Expanded(child: search),
                  ...tools,
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [
                  search,
                  Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: tools),
                ],
              ),
      ),
    );
  }

  Widget _badge(AdminStrings s, Operator op) => ZV31StatusTag(s[op.active ? 'adActive' : 'adInactive'], tone: op.active ? ZV31Tone.success : ZV31Tone.neutral);

  Widget _menu(AdminStrings s, Operator op) {
    if (!_canAct(op)) return const SizedBox.shrink();
    return PopupMenuButton<String>(
      key: Key('op-menu-${op.subject}'),
      tooltip: s['adActions'],
      onSelected: (v) => v == 'role' ? _changeRole(op) : _toggle(op),
      itemBuilder: (_) => [
        PopupMenuItem(key: Key('op-role-${op.subject}'), value: 'role', child: Text(s['adChangeRole'])),
        PopupMenuItem(key: Key('op-toggle-${op.subject}'), value: 'toggle', child: Text(s[op.active ? 'adDeactivate' : 'adActivate'])),
      ],
    );
  }

  /// Why an operator has no actions: the caller's own row, or a deployment-configured one.
  String? _note(AdminStrings s, Operator op) => op.subject == widget.access.me?.subject
      ? s['adYou']
      : _bootstrap.contains(op.subject)
      ? s['adBootstrap']
      : null;

  Widget _identity(BuildContext context, AdminStrings s, Operator op) {
    final z = ZV31.of(context);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    final note = _note(s, op);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          op.displayName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: ZV31Text.bodyStrong.copyWith(color: z.ink),
        ),
        Wrap(
          spacing: 4,
          children: [
            Text('sub ${v31Id(op.subject)}', style: muted),
            if (note != null) ...[Text('·', style: muted), Text(note, style: muted)],
          ],
        ),
      ],
    );
  }

  /// The flat row of frame 9615:422204. It draws no menu, so the row itself opens the role change and the
  /// (de)activation for those who may use them: revoking access has to stay possible from a phone.
  Widget _phoneRow(BuildContext context, AdminStrings s, Operator op) {
    final z = ZV31.of(context);
    return InkWell(
      key: Key('op-${op.subject}'),
      onTap: _canAct(op) ? () => _actions(context, s, op) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          spacing: 12,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(op.displayName, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
                  Text(s.role(op.role), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                ],
              ),
            ),
            Text(s[op.active ? 'adActive' : 'adInactive'], style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
          ],
        ),
      ),
    );
  }

  Future<void> _actions(BuildContext context, AdminStrings s, Operator op) async {
    final role = await showModalBottomSheet<bool>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(key: Key('op-role-${op.subject}'), title: Text(s['adChangeRole']), onTap: () => Navigator.of(context).pop(true)),
            ListTile(
              key: Key('op-toggle-${op.subject}'),
              title: Text(s[op.active ? 'adDeactivate' : 'adActivate']),
              onTap: () => Navigator.of(context).pop(false),
            ),
          ],
        ),
      ),
    );
    if (role == null || !mounted) return;
    await (role ? _changeRole(op) : _toggle(op));
  }

  Widget _card(BuildContext context, AdminStrings s, Operator op) {
    final z = ZV31.of(context);
    return V31Pane(
      key: Key('op-${op.subject}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: _identity(context, s, op)),
              _menu(s, op),
            ],
          ),
          const SizedBox(height: ZSpace.sm),
          Wrap(
            spacing: ZSpace.sm,
            runSpacing: ZSpace.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(s.role(op.role), style: ZV31Text.body.copyWith(color: z.ink)),
              _badge(s, op),
              Text('${s['adThAdded']}: ${v31Day(s.lang, op.createdAt.toLocal())}', style: ZV31Text.caption.copyWith(color: z.inkMuted)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _table(BuildContext context, AdminStrings s, List<Operator> items, bool split) {
    final current = split ? _current?.subject : null;
    return V31Table(
      key: const Key('operators-table'),
      columns: [(s['adThAdmin'], 32), (s['adThRole'], 34), (s['adThStatus'], 20), (s['adThAdded'], 16)],
      // With the side panel the actions live there; without it the row menu is the only way to them.
      trailingWidth: split ? 0 : 48,
      rows: [
        for (final op in items)
          (
            key: Key('op-${op.subject}'),
            selected: op.subject == current,
            onTap: split ? () => setState(() => _selected = op.subject) : null,
            cells: [
              _identity(context, s, op),
              Text(s.role(op.role)),
              Align(alignment: Alignment.centerLeft, child: _badge(s, op)),
              Text(v31Day(s.lang, op.createdAt.toLocal()).split(' ').take(2).join(' ')),
              if (!split) _menu(s, op),
            ],
          ),
      ],
    );
  }

  Widget _panel(BuildContext context, AdminStrings s, Operator op) {
    final z = ZV31.of(context);
    final own = SettingsV31Strings.of(context);
    final inviter = _rows.where((o) => o.subject == op.invitedBy).firstOrNull?.displayName ?? v31Id(op.invitedBy);
    return V31Pane(
      key: const Key('operator-panel'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    spacing: 12,
                    children: [
                      ExcludeSemantics(child: ZV31Avatar(initials: initialsOf(op.displayName), size: 56)),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(op.displayName, style: ZV31Text.title.copyWith(color: z.ink)),
                            Text(
                              '${s.role(op.role)} · ${s[op.active ? 'adActive' : 'adInactive'].toLowerCase()}',
                              style: ZV31Text.caption.copyWith(color: z.inkMuted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  V31Heading(own['account']),
                  V31Line(own['subject'], v31Id(op.subject)),
                  V31Line(own['role'], s.role(op.role)),
                  V31Line(own['invitedBy'], inviter),
                  V31Line(own['added'], v31Day(s.lang, op.createdAt.toLocal())),
                  V31Line(own['changed'], v31Day(s.lang, op.updatedAt.toLocal())),
                  const SizedBox(height: 8),
                  Text(own['rolesNote'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                ],
              ),
            ),
          ),
          if (_canAct(op)) ...[
            const SizedBox(height: 12),
            OutlinedButton(
              key: const Key('op-panel-role'),
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
              onPressed: () => _changeRole(op),
              child: Text(s['adChangeRole'], textAlign: TextAlign.center),
            ),
            const SizedBox(height: 8),
            FilledButton(
              key: const Key('op-panel-toggle'),
              style: op.active ? v31DangerStyle(context) : FilledButton.styleFrom(minimumSize: const Size(0, 48)),
              onPressed: () => _toggle(op),
              child: Text(s[op.active ? 'adDeactivate' : 'adActivate'], textAlign: TextAlign.center),
            ),
          ],
        ],
      ),
    );
  }
}
