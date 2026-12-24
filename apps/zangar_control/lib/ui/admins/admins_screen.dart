import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../admin/access.dart';
import '../form_page.dart';
import '../localization/admin_strings.dart';
import '../section_layout.dart';
import '../table/table_strings.dart';
import 'admin_parts.dart';
import 'audit_view.dart';
import 'invite_form.dart';
import 'operators_view.dart';

enum _Tab { operators, audit, sessions, security }

/// Administrators section (102-108): operators, audit log, and honest absence for sessions and security events.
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

  List<_Tab> get _tabs => [
    if (widget.access.can(Perm.adminsManage)) _Tab.operators,
    if (widget.access.can(Perm.auditRead)) _Tab.audit,
    _Tab.sessions,
    _Tab.security,
  ];

  Future<void> _invite() async {
    final s = AdminStrings.of(context);
    final done = await pushFormPage(context, InviteForm(api: widget.access.admin!));
    if (done != true || !mounted) return;
    setState(() => _version++);
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(s['adDoneInvite'])));
  }

  String _label(AdminStrings s, _Tab tab) => switch (tab) {
    _Tab.operators => s['adTabList'],
    _Tab.audit => s['adTabAudit'],
    _Tab.sessions => s['adTabSessions'],
    _Tab.security => s['adTabSecurity'],
  };

  Widget _body(AdminStrings s, _Tab tab) => switch (tab) {
    _Tab.operators => OperatorsView(
      key: const Key('admin-operators'),
      access: widget.access,
      version: _version,
    ),
    _Tab.audit => AuditView(key: const Key('admin-audit'), api: widget.access.admin!),
    _Tab.sessions => ZStateView(
      key: const Key('admin-absent-sessions'),
      icon: Icons.devices_outlined,
      title: s['adSessionsTitle'],
      message: s['adAbsentBody'],
    ),
    _Tab.security => ZStateView(
      key: const Key('admin-absent-security'),
      icon: Icons.shield_outlined,
      title: s['adSecurityTitle'],
      message: s['adAbsentBody'],
    ),
  };

  @override
  Widget build(BuildContext context) {
    final s = AdminStrings.of(context);
    final tabs = _tabs;
    final tab = tabs.contains(_tab) ? _tab : tabs.first;
    final compact = isCompactWidth(context);
    final canInvite = widget.access.can(Perm.adminsManage) && tab == _Tab.operators;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: tab == _Tab.operators ? TableStrings.of(context)['adListTitle'] : s['adTitle'],
          subtitle: s['adSubtitle'],
          actions: [
            if (canInvite)
              compact
                  ? IconButton.filled(
                      key: const Key('admin-invite'),
                      tooltip: s['adInvite'],
                      onPressed: _invite,
                      icon: const Icon(Icons.person_add_alt_1_outlined),
                    )
                  : FilledButton.icon(
                      key: const Key('admin-invite'),
                      style: inlineButton,
                      onPressed: _invite,
                      icon: const Icon(Icons.add),
                      label: Text(s['adInvite']),
                    ),
          ],
        ),
        const SizedBox(height: ZSpace.sm),
        ScrollableTabs(
          children: [
            for (final t in tabs)
              KeyedSubtree(
                key: Key('admin-tab-${t.name}'),
                child: TopTab(label: _label(s, t), selected: t == tab, onTap: () => setState(() => _tab = t)),
              ),
          ],
        ),
        const Divider(height: 1),
        Expanded(child: _body(s, tab)),
      ],
    );
  }
}
