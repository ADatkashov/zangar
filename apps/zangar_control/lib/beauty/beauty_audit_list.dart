import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/people_table.dart';
import '../ui/people_v31.dart';
import '../ui/strings.dart';
import 'beauty_kit.dart';
import 'beauty_pager.dart';

/// The words of an audited action; an unknown wire action is shown as is.
String beautyActionLabel(Strings s, String action) {
  final key = 'beautyAct_$action';
  final text = s[key];
  return text == key ? action : text;
}

Widget _emptyText(BuildContext context) => Padding(
      padding: const EdgeInsets.all(16),
      child: Text(
        Strings.of(context)['beautyAuditEmpty'],
        style: ZV31Text.body.copyWith(color: ZV31.of(context).inkMuted),
      ),
    );

/// History tab of a salon (V3.1 127:248036): what operators did to it, its masters and its services. The log filters
/// by one target at a time, so each is asked for and the answers are merged (the latest 100 per target).
class BeautyAuditHistory extends StatelessWidget {
  const BeautyAuditHistory({super.key, required this.api, required this.salon});
  final BeautyControlApi api;
  final ControlSalonDetail salon;

  Future<List<(ControlAuditEntry, String?)>> _load() async {
    final targets = [
      ('partner', salon.salon.id, null as String?),
      for (final m in salon.specialists) ('specialist', m.id, m.name),
      for (final v in salon.services) ('service', v.id, v.title),
    ];
    final pages = await Future.wait([
      for (final (type, id, _) in targets) api.auditLog(targetType: type, targetId: id, size: 100),
    ]);
    return [
      for (final (i, page) in pages.indexed)
        for (final entry in page.items) (entry, targets[i].$3),
    ]..sort((a, b) => b.$1.at.compareTo(a.$1.at));
  }

  @override
  Widget build(BuildContext context) => BeautyLoad<List<(ControlAuditEntry, String?)>>(
        load: _load,
        builder: (context, entries, _) => entries.isEmpty ? _emptyText(context) : _table(context, entries),
      );

  Widget _table(BuildContext context, List<(ControlAuditEntry, String?)> entries) {
    final s = Strings.of(context);
    return PTable(
      minWidth: 760,
      columns: [
        pFixed(s['beautyColWhen'], 180),
        pFixed(s['beautyColWho'], 160),
        pFlex(s['beautyColAction'], 3),
        pFlex(s['beautyColReason'], 2),
      ],
      rows: [
        for (final (i, (entry, name)) in entries.indexed)
          () {
            final when = formatWhen(s.lang, entry.at);
            final action = [beautyActionLabel(s, entry.action), ?name].join(' · ');
            final who = s['beautyActor_control'];
            return (
              key: Key('beauty-audit-$i'),
              onTap: null,
              selected: false,
              cells: <Widget>[Text(when), Text(who), Text(action), Text(entry.reason ?? '—')],
              narrow: PNarrowRow(title: Text(action), lines: ['$when · $who', ?entry.reason]),
            );
          }(),
      ],
    );
  }
}

/// The action log beside the operator registry (V3.1 127:248254). [names] maps an operator's subject to their name;
/// an entry carries no name of what it changed, only operators are known.
class BeautyAuditPanel extends StatefulWidget {
  const BeautyAuditPanel({super.key, required this.api, this.names = const {}});
  final BeautyControlApi api;
  final Map<String, String> names;

  @override
  State<BeautyAuditPanel> createState() => _BeautyAuditPanelState();
}

class _BeautyAuditPanelState extends State<BeautyAuditPanel> {
  static const _pageSize = 20;
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return PCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s['beautyAudit'], style: ZV31Text.subtitle.copyWith(color: ZV31.of(context).ink)),
          BeautyLoad<BeautyPageOf<ControlAuditEntry>>(
            version: _page,
            load: () => widget.api.auditLog(page: _page, size: _pageSize),
            builder: (context, data, _) => data.total == 0
                ? _emptyText(context)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final entry in data.items) _row(context, entry),
                      if (data.total > _pageSize)
                        BeautyPager(data: data, page: _page, pageSize: _pageSize, onPage: (v) => setState(() => _page = v)),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, ControlAuditEntry e) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final target = e.targetType == 'operator' ? widget.names[e.targetId] : null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusControl)),
            child: Icon(
              switch (e.action) {
                'partner.created' => Icons.apartment,
                'review.published' => Icons.check,
                'operator.invited' => Icons.add,
                _ => Icons.verified_user_outlined,
              },
              size: 20,
              color: z.ink,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text([beautyActionLabel(s, e.action), ?target].join(' · '), style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
                Text(
                  '${widget.names[e.actorSubject] ?? maskedId(e.actorSubject)} · ${formatWhen(s.lang, e.at)}',
                  style: ZV31Text.caption.copyWith(color: z.inkMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
