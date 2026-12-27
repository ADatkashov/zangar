import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../marketing/marketing_center_api.dart';
import '../localization/loc.dart';
import 'marketing_format.dart';
import 'marketing_lists.dart';
import 'marketing_paged_list.dart';

/// Promo codes (slot 085): code, kind, value, limits, period, status, with the server's status and discount-type filters.
/// The server stores no promo name, so rows are identified by the code.
class MarketingPromosView extends StatefulWidget {
  const MarketingPromosView({super.key, required this.api, this.onOpen, this.revision = 0});
  final MarketingCenterApi api;

  /// Opens the promo card; null when there is no promo client (rows are then not tappable).
  final void Function(String id)? onOpen;

  /// Changed by the owner after a create or edit, to re-read the list.
  final int revision;

  @override
  State<MarketingPromosView> createState() => _MarketingPromosViewState();
}

class _MarketingPromosViewState extends State<MarketingPromosView> {
  String _kind = '';

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    return MarketingPagedList<MktPromoRow>(
      keyPrefix: 'mp',
      statusPrefix: 'mcSt',
      refreshKey: '${widget.revision}:$_kind',
      filters: Wrap(spacing: ZSpace.xs, runSpacing: ZSpace.xs, children: [
        for (final (k, label) in [('', l['prAllKinds']), ('percent', l['prPercent']), ('fixed', l['prFixed'])])
          ChoiceChip(key: Key('mp-kind-${k.isEmpty ? 'all' : k}'), label: Text(label), selected: _kind == k, onSelected: (_) => setState(() => _kind = k)),
      ]),
      fetch: (status, q, offset, limit) async => (page: await widget.api.promos(status: status, kind: _kind, q: q, offset: offset, limit: limit), summary: null),
      rowBuilder: (context, r) {
        final value = r.kind == 'percent' ? '${r.value}%' : tenge(r.value);
        final open = widget.onOpen;
        return marketingRowCard(context, 'mp-row-${r.id}', r.code, '${codeLabel(l, 'mcPromoKind', r.kind)} · $value', r.status, codeLabel(l, 'mcSt', r.status), [
          '${l['mcPromoUsed']}: ${r.used}${r.totalLimit == null ? '' : ' / ${r.totalLimit}'} · ${r.perUserLimit} ${l['mcPromoPerUser']}',
          '${shortDate(r.startsAt)} – ${shortDate(r.endsAt)}',
          if (r.minOrderTenge > 0) '${l['mcPromoMinOrder']}: ${tenge(r.minOrderTenge)}',
          if (r.budgetTenge != null) '${l['mcPromoBudget']}: ${tenge(r.budgetTenge!)} · ${l['mcPromoSpent']}: ${tenge(r.spentTenge)}',
        ], onTap: open == null ? null : () => open(r.id));
      },
    );
  }
}
