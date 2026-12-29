import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/control_tabs.dart';
import '../ui/section_layout.dart';
import '../ui/strings.dart';
import 'beauty_audit_list.dart';
import 'beauty_invite_dialog.dart';
import 'beauty_kit.dart';

/// Beauty's own operators, roles and audit log (ADR-016). They are separate from the Home Services administrators.
/// The API has no search, filters or export.
class BeautyOperatorsScreen extends StatefulWidget {
  const BeautyOperatorsScreen({
    super.key,
    required this.api,
    required this.selfSubject,
    required this.canManage,
    required this.canAudit,
  });
  final BeautyControlApi api;
  final String selfSubject;
  final bool canManage;
  final bool canAudit;

  @override
  State<BeautyOperatorsScreen> createState() => _BeautyOperatorsScreenState();
}

class _BeautyOperatorsScreenState extends State<BeautyOperatorsScreen> {
  late String _tab = widget.canManage ? 'operators' : 'audit';
  int _version = 0;
  List<String> _bootstrap = const [];

  void _changed(bool ok) {
    if (ok && mounted) setState(() => _version++);
  }

  Future<void> _invite() async => _changed(await showBeautyInvite(context, widget.api));

  Future<void> _setRole(ControlOperator o, String role) async =>
      _changed(await runBeauty(context, () => widget.api.changeOperatorRole(o.subject, role)));

  Future<void> _setActive(ControlOperator o) async {
    final s = Strings.of(context);
    final reason = await askReason(context,
        title: s[o.active ? 'beautyDeactivate' : 'beautyActivate'], required: false);
    if (reason == null || !mounted) return;
    _changed(await runBeauty(context,
        () => widget.api.setOperatorActive(o.subject, !o.active, reason: reason.isEmpty ? null : reason)));
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: s['tabAdmins'],
          subtitle: s['beautyOperatorsNote'],
          actions: [
            if (widget.canManage)
              FilledButton.icon(
                key: const Key('beauty-operator-new'),
                onPressed: _invite,
                icon: const Icon(Icons.add),
                label: Text(s['beautyInvite']),
              ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: ZSpace.md),
          child: UnderlineTabs(
            keyPrefix: 'beauty-admins-',
            selected: _tab,
            onSelect: (v) => setState(() => _tab = v),
            items: [
              if (widget.canManage) TabItem('operators', s['beautyOperators']),
              if (widget.canAudit) TabItem('audit', s['beautyAudit']),
            ],
          ),
        ),
        Expanded(
          child: _tab == 'audit'
              ? BeautyAuditList(api: widget.api)
              : BeautyPaged<ControlOperator>(
                  version: _version,
                  emptyText: _bootstrap.isEmpty ? s['beautyOperatorsEmpty'] : '${s['beautyOperatorsEmpty']} ${s['beautyBootstrap']}',
                  fetch: (page, size) async {
                    final result = await widget.api.operators(page: page, size: size);
                    _bootstrap = result.bootstrap;
                    return result.page;
                  },
                  row: (context, o, _) => _row(context, o),
                ),
        ),
      ],
    );
  }

  Widget _row(BuildContext context, ControlOperator o) {
    final s = Strings.of(context);
    final editable = o.subject != widget.selfSubject && !_bootstrap.contains(o.subject);
    return Padding(
      key: Key('beauty-operator-${o.subject}'),
      padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.sm),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: ZSpace.md,
        runSpacing: ZSpace.xs,
        children: [
          SizedBox(width: 280, child: TwoLine(o.name, o.subject, bold: true)),
          BeautyPill(s[o.active ? 'beautyActive' : 'beautyOff'], o.active ? ZStatusKind.success : ZStatusKind.neutral),
          if (editable)
            DropdownButton<String>(
              key: Key('beauty-role-${o.subject}'),
              value: o.role,
              items: [
                for (final role in beautyOperatorRoles) DropdownMenuItem(value: role, child: Text(s['beautyRole_$role'])),
              ],
              onChanged: (role) {
                if (role != null && role != o.role) _setRole(o, role);
              },
            )
          else
            Text(s['beautyRole_${o.role}']),
          if (editable)
            OutlinedButton(
              key: Key('beauty-active-${o.subject}'),
              onPressed: () => _setActive(o),
              child: Text(s[o.active ? 'beautyDeactivate' : 'beautyActivate']),
            ),
        ],
      ),
    );
  }
}
