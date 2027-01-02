import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/people_table.dart';
import '../ui/people_v31.dart';
import '../ui/strings.dart';
import 'beauty_audit_list.dart';
import 'beauty_invite_dialog.dart';
import 'beauty_kit.dart';
import 'beauty_pager.dart';

/// Beauty's own operators and audit log (ADR-016), V3.1 127:248254. They are separate from the Home Services
/// administrators. The API has no search, filters or export.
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
  static const _pageSize = 20;
  int _version = 0;
  int _page = 0;

  /// Names of the operators seen, for the log beside them.
  Map<String, String> _names = const {};
  bool _hasBootstrap = false;

  void _changed(bool ok) {
    if (ok && mounted) setState(() => _version++);
  }

  Future<void> _invite() async => _changed(await showBeautyInvite(context, widget.api));

  Future<void> _setActive(ControlOperator o) async {
    final s = Strings.of(context);
    final label = s[o.active ? 'beautyDeactivate' : 'beautyActivate'];
    final reason = await askReason(context, title: label, required: false, action: label, body: o.name, danger: o.active);
    if (reason == null || !mounted) return;
    _changed(await runBeauty(
        context, () => widget.api.setOperatorActive(o.subject, !o.active, reason: reason.isEmpty ? null : reason)));
  }

  Future<ControlOperators> _load() async {
    final result = await widget.api.operators(page: _page, size: _pageSize);
    if (mounted) {
      setState(() {
        _names = {..._names, for (final o in result.page.items) o.subject: o.name};
        _hasBootstrap = result.bootstrap.isNotEmpty;
      });
    }
    return result;
  }

  @override
  Widget build(BuildContext context) => PeopleTheme(builder: _content);

  Widget _content(BuildContext context) {
    final s = Strings.of(context);
    final table = widget.canManage
        ? BeautyLoad<ControlOperators>(version: (_page, _version), load: _load, builder: (context, data, _) => _table(context, data))
        : null;
    final log = widget.canAudit ? BeautyAuditPanel(key: ValueKey(_version), api: widget.api, names: _names) : null;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      children: [
        if (widget.canManage) ...[
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 16,
            runSpacing: 8,
            children: [
              Text(
                _hasBootstrap ? s['beautyBootstrap'] : '',
                style: ZV31Text.caption.copyWith(color: ZV31.of(context).inkMuted),
              ),
              FilledButton.icon(
                key: const Key('beauty-operator-new'),
                style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(64, 48))),
                onPressed: _invite,
                icon: const Icon(Icons.add),
                label: Text(s['beautyInvite']),
              ),
            ],
          ),
          const SizedBox(height: 16),
        ],
        LayoutBuilder(
          builder: (context, bounds) => bounds.maxWidth < 1000 || table == null || log == null
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [?table, if (table != null && log != null) const SizedBox(height: 16), ?log],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [Expanded(child: table), const SizedBox(width: 16), SizedBox(width: 460, child: log)],
                ),
        ),
      ],
    );
  }

  Widget _table(BuildContext context, ControlOperators data) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    if (data.page.total == 0) {
      return ZStateView(key: const Key('beauty-empty'), icon: Icons.inbox_outlined, title: s['beautyOperatorsEmpty']);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PTable(
          minWidth: 560,
          columns: [
            pFlex(s['beautyColOperator'], 3),
            pFlex(s['beautyColRole'], 2),
            pFixed(s['beautyColStatus'], 130),
            pFixed(s['beautyColAction'], 130),
          ],
          rows: [
            for (final o in data.page.items)
              () {
                final bootstrap = data.bootstrap.contains(o.subject);
                final subject = ['sub ${maskedId(o.subject)}', if (bootstrap) s['beautyBootstrapMark']].join(' · ');
                final role = s['beautyRole_${o.role}'];
                final tag = PTag(tone: o.active ? PTone.success : PTone.neutral, label: s[o.active ? 'beautyActive' : 'beautyOff']);
                final Widget action = o.subject == widget.selfSubject || bootstrap
                    ? const Text('—')
                    : TextButton(
                        key: Key('beauty-active-${o.subject}'),
                        style: TextButton.styleFrom(foregroundColor: z.ink, padding: EdgeInsets.zero, minimumSize: const Size(48, 48), textStyle: ZV31Text.body),
                        onPressed: () => _setActive(o),
                        child: Text(s[o.active ? 'beautyDeactivate' : 'beautyActivate']),
                      );
                return (
                  key: Key('beauty-operator-${o.subject}'),
                  onTap: null,
                  selected: false,
                  cells: <Widget>[PTitleCell(title: Text(o.name), caption: subject), Text(role), tag, action],
                  narrow: PNarrowRow(
                    title: Text(o.name),
                    lines: [subject, role],
                    trailing: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [tag, action]),
                  ),
                );
              }(),
          ],
        ),
        if (data.page.total > _pageSize)
          BeautyPager(data: data.page, page: _page, pageSize: _pageSize, onPage: (v) => setState(() => _page = v)),
      ],
    );
  }
}
