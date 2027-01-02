import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../admin/access.dart';
import '../localization/admin_strings.dart';
import '../localization/settings_v31_loc.dart';
import '../section_layout.dart';
import '../settings/settings_common.dart' show settingsPhone;
import '../settings/v31_parts.dart';
import 'audit_view.dart';
import 'invite_form.dart';
import 'operators_view.dart';

enum _Tab { operators, audit, security }

/// Administrators section (frame 127:247286): operators, audit log, and an honest absence for security events.
/// Tabs and actions the operator's permissions do not allow are not rendered at all.
class AdminsScreen extends StatefulWidget {
  const AdminsScreen({super.key, required this.access});
  final ControlAccess access;

  @override
  State<AdminsScreen> createState() => _AdminsScreenState();
}

class _AdminsScreenState extends State<AdminsScreen> {
  _Tab _tab = _Tab.operators;
  int _version = 0;

  List<_Tab> get _tabs => [if (widget.access.can(Perm.adminsManage)) _Tab.operators, if (widget.access.can(Perm.auditRead)) _Tab.audit, _Tab.security];

  Future<void> _invite() async {
    final s = AdminStrings.of(context);
    final done = await showInviteForm(context, widget.access.admin!);
    if (done != true || !mounted) return;
    setState(() => _version++);
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(s['adDoneInvite'])));
  }

  // The desktop frame names the first tab after the section, the phone one «Операторы».
  String _label(AdminStrings s, _Tab tab, bool compact) => switch (tab) {
    _Tab.operators => s[compact ? 'adTabList' : 'adTabListWide'],
    _Tab.audit => s['adTabAudit'],
    _Tab.security => s['adTabSecurity'],
  };

  Widget _body(AdminStrings s, _Tab tab) => switch (tab) {
    _Tab.operators => OperatorsView(key: const Key('admin-operators'), access: widget.access, version: _version),
    _Tab.audit => AuditView(key: const Key('admin-audit'), api: widget.access.admin!),
    _Tab.security => _absent('security', s['adSecurityTitle'], s['adAbsentBody']),
  };

  /// An honest absence: the service has no such data.
  Widget _absent(String id, String title, String body) => Center(
    child: SingleChildScrollView(
      key: Key('admin-absent-$id'),
      child: ZV31State.noAccess(title: title, body: body),
    ),
  );

  @override
  Widget build(BuildContext context) => v31Scope(_page);

  Widget _page(BuildContext context) {
    final s = AdminStrings.of(context);
    // The phone frame 9615:422204 draws one chip and no invite; the journal and security have their own sections.
    final phone = settingsPhone(context);
    final tabs = phone ? [_tabs.first] : _tabs;
    final tab = tabs.contains(_tab) ? _tab : tabs.first;
    final compact = isCompactWidth(context);
    final canInvite = !phone && widget.access.can(Perm.adminsManage) && tab == _Tab.operators;
    final chips = [
      for (final t in tabs)
        V31TabChip(key: Key('admin-tab-${t.name}'), label: _label(s, t, compact), selected: t == tab, onTap: () => setState(() => _tab = t)),
    ];
    return Material(
      color: ZV31.of(context).bg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(compact ? 12 : 24, compact ? 12 : 24, compact ? 12 : 24, 8),
            child: Row(
              children: [
                Expanded(
                  child: compact
                      ? SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(spacing: 8, children: chips),
                        )
                      : Wrap(spacing: 8, runSpacing: 8, children: chips),
                ),
                if (canInvite) ...[
                  const SizedBox(width: 12),
                  compact
                      ? IconButton.filled(
                          key: const Key('admin-invite'),
                          tooltip: s['adInvite'],
                          onPressed: _invite,
                          icon: const Icon(Icons.person_add_alt_1_outlined),
                        )
                      : FilledButton.icon(
                          key: const Key('admin-invite'),
                          style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                          onPressed: _invite,
                          icon: const Icon(Icons.add),
                          label: Text(SettingsV31Strings.of(context)['add']),
                        ),
                ],
              ],
            ),
          ),
          Expanded(child: _body(s, tab)),
        ],
      ),
    );
  }
}
