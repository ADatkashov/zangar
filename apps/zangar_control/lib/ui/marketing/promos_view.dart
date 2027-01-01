import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../marketing/marketing_center_api.dart';
import '../finance_v31_table.dart';
import '../localization/loc.dart';
import 'marketing_format.dart';
import 'marketing_lists.dart';
import 'marketing_paged_list.dart';
import 'phone/phone_list.dart';
import 'promo_panel.dart';

/// Promo codes (slot 085, Figma 127:246978): code, discount, period, uses and status, with the server's status and
/// discount-type filters and the panel of the chosen code. The server stores no promo name, so rows are identified by
/// the code.
class MarketingPromosView extends StatefulWidget {
  const MarketingPromosView({super.key, required this.api, this.onOpen, this.revision = 0, this.actions = const [], this.onCreate});
  final MarketingCenterApi api;

  /// Opens the promo card; null when there is no promo client (rows are then not tappable).
  final void Function(String id)? onOpen;

  /// Changed by the owner after a create or edit, to re-read the list.
  final int revision;

  /// Section actions above the list.
  final List<Widget> actions;

  /// The create button of the phone list; null leaves it out.
  final VoidCallback? onCreate;

  @override
  State<MarketingPromosView> createState() => _MarketingPromosViewState();
}

class _MarketingPromosViewState extends State<MarketingPromosView> {
  String _kind = '';
  String? _chosen;

  MktPromoRow _current(List<MktPromoRow> rows) =>
      rows.firstWhere((r) => r.id == _chosen, orElse: () => rows.first);

  Widget _table(BuildContext context, List<MktPromoRow> rows, bool withSide) {
    final l = Loc.of(context);
    final open = widget.onOpen;
    final current = withSide ? _current(rows).id : null;
    return V31Table(
      columns: [
        V31Column(l['mcThPromo']),
        V31Column(l['mcThDiscount'], width: 110),
        V31Column(l['mcThPeriod'], width: 196),
        V31Column(l['mcThUsed'], width: 130),
        V31Column(l['mcThStatus'], width: 167),
      ],
      rows: [
        for (final r in rows)
          V31Row(
            key: Key('mp-row-${r.id}'),
            selected: r.id == current,
            onTap: withSide
                ? () => setState(() => _chosen = r.id)
                : open == null
                ? null
                : () => open(r.id),
            cells: [
              V31Cell(r.code, strong: true, sub: r.minOrderTenge > 0 ? '${l['mcPromoMinOrder']}: ${tenge(r.minOrderTenge)}' : null),
              V31Cell(promoDiscount(r)),
              V31Cell('${shortDate(r.startsAt)} – ${shortDate(r.endsAt)}'),
              V31Cell('${spaced(r.used)}${r.totalLimit == null ? '' : ' / ${spaced(r.totalLimit!)}'}'),
              ZV31StatusTag(codeLabel(l, 'mcSt', r.status), tone: marketingTone(r.status)),
            ],
          ),
      ],
    );
  }

  List<Widget> _kinds(Loc l, [VoidCallback? rebuild]) => [
    Wrap(spacing: 8, children: [
      for (final (k, label) in [('', l['prAllKinds']), ('percent', l['prPercent']), ('fixed', l['prFixed'])])
        ZV31Chip(
          key: Key('mp-kind-${k.isEmpty ? 'all' : k}'),
          label: label,
          selected: _kind == k,
          onTap: () {
            setState(() => _kind = k);
            rebuild?.call();
          },
        ),
    ]),
  ];

  /// The lines under a code on a phone; without a card to open, the row also carries the terms.
  List<String> _lines(Loc l, MktPromoRow r) => [
    '${codeLabel(l, 'mcPromoKind', r.kind)} · ${promoDiscount(r).replaceFirst('−', '')} · ${codeLabel(l, 'mcSt', r.status)}',
    if (widget.onOpen == null) ..._terms(l, r),
  ];

  List<String> _terms(Loc l, MktPromoRow r) => [
    '${l['mcPromoUsed']}: ${r.used}${r.totalLimit == null ? '' : ' / ${r.totalLimit}'} · ${r.perUserLimit} ${l['mcPromoPerUser']}',
    '${shortDate(r.startsAt)} – ${shortDate(r.endsAt)}',
    if (r.minOrderTenge > 0) '${l['mcPromoMinOrder']}: ${tenge(r.minOrderTenge)}',
    if (r.budgetTenge != null) '${l['mcPromoBudget']}: ${tenge(r.budgetTenge!)} · ${l['mcPromoSpent']}: ${tenge(r.spentTenge)}',
  ];

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    return MarketingPagedList<MktPromoRow>(
      keyPrefix: 'mp',
      statusPrefix: 'mcSt',
      refreshKey: '${widget.revision}:$_kind',
      actions: widget.actions,
      searchHint: l['mcSearchCode'],
      table: _table,
      side: (context, rows) => PromoPanel(row: _current(rows), onOpen: widget.onOpen),
      filters: _kinds(l).single,
      phone: MktPhoneList<MktPromoRow>(
        createKey: const Key('mkt-create-promo'),
        createLabel: l['prCreate'],
        onCreate: widget.onCreate,
        filters: (rebuild) => _kinds(l, rebuild),
        filtered: _kind.isNotEmpty,
        row: (context, r) => PhoneListRow(
          key: Key('mp-row-${r.id}'),
          title: r.code,
          lines: _lines(l, r),
          onTap: widget.onOpen == null ? null : () => widget.onOpen!(r.id),
        ),
      ),
      fetch: (status, q, offset, limit) async => (page: await widget.api.promos(status: status, kind: _kind, q: q, offset: offset, limit: limit), summary: null),
      rowBuilder: (context, r) {
        final open = widget.onOpen;
        return marketingRowCard(context, 'mp-row-${r.id}', r.code, '${codeLabel(l, 'mcPromoKind', r.kind)} · ${promoDiscount(r)}', r.status, codeLabel(l, 'mcSt', r.status), _terms(l, r), onTap: open == null ? null : () => open(r.id));
      },
    );
  }
}
