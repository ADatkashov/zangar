import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../finance/finance_api.dart';
import '../amount_format.dart';
import '../finance_v31.dart';
import '../localization/loc.dart';
import '../strings.dart';
import '../table/table_kit.dart' show wideTable;
import 'ops_parts.dart';
import 'payout_card.dart';
import 'server_list.dart';

/// Partner accruals (slots 064/065, refs 018/033). Ledger accruals, not bank transfers: no payout number, bank details,
/// paid-out status or «create payout».
class PayoutsView extends StatefulWidget {
  const PayoutsView({super.key, required this.api, this.direct = false});
  final FinanceApi api;

  /// The platform takes no client money: there is nothing to accrue or pay out.
  final bool direct;

  @override
  State<PayoutsView> createState() => _PayoutsViewState();
}

class _PayoutsViewState extends State<PayoutsView> {
  String _q = '';
  DateTimeRange? _range;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final l = Loc.of(context);
    return ServerList<FinancePayoutPage>(
      bare: true,
      gutter: v31Gutter(context),
      queryKey: (_q, _range),
      emptyText: s['finPayoutsEmpty'],
      emptyBody: widget.direct ? s['finPayoutsDirectEmpty'] : null,
      emptyGlyph: ZV31Glyph.wallet,
      fetch: (offset, limit) =>
          widget.api.payouts(q: _q, from: _range?.start, to: _range?.end, limit: limit, offset: offset),
      total: (p) => p.total,
      count: (p) => p.items.length,
      header: (context, page) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.direct)
            V31Banner(title: l['pay.v31.bannerTitle'], body: l['pay.v31.bannerBody'])
          else
            V31Banner(title: s['finPayoutsNotice'], body: l['op.accruals']),
          const SizedBox(height: 12),
          V31KpiRow(
            children: [
              V31Kpi(
                key: const Key('kpi-pay-partners'),
                label: s['finPayoutPartners'],
                value: page == null ? '—' : '${page.total}',
              ),
              V31Kpi(key: const Key('kpi-pay-net'), label: s['finPayoutNet'], value: formatTenge(page?.netTenge)),
              V31Kpi(
                key: const Key('kpi-pay-clawback'),
                label: s['finClawback'],
                value: formatTenge(page?.clawbackTenge),
              ),
            ],
          ),
          // Frame 127:253062 (direct payment) has no period or company filter.
          if (!widget.direct) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                V31Period(range: _range, onChanged: (v) => setState(() => _range = v)),
                SizedBox(
                  width: 320,
                  child: OpsSearch(hint: l['op.partner'], onChanged: (v) => setState(() => _q = v)),
                ),
              ],
            ),
          ],
        ],
      ),
      body: (context, page) => LayoutBuilder(
        builder: (context, c) =>
            wideTable(context, c.maxWidth) ? _table(context, page.items) : _cards(context, page.items),
      ),
    );
  }

  void _open(FinancePayout p) => showPayoutCard(context, widget.api, p, range: _range);

  Widget _table(BuildContext context, List<FinancePayout> items) {
    final s = Strings.of(context);
    return V31Table(
      columns: [
        V31Column(s['spThCompany'], flex: 3),
        V31Column(s['finPayable'], flex: 2),
        V31Column(s['finClawback'], flex: 2),
        V31Column(s['finNet'], flex: 2),
        V31Column(s['finLegs'], width: 110),
      ],
      rows: [
        for (final p in items)
          V31Row(
            key: Key('payout-${p.partnerId}'),
            onTap: () => _open(p),
            cells: [
              V31Cell(p.partnerName, strong: true),
              V31Cell(formatTenge(p.payableTenge)),
              V31Cell(formatTenge(p.clawbackTenge)),
              V31Cell(formatTenge(p.netTenge)),
              V31Cell('${p.legs}'),
            ],
          ),
      ],
    );
  }

  Widget _cards(BuildContext context, List<FinancePayout> items) {
    final s = Strings.of(context);
    final l = Loc.of(context);
    return Column(
      children: [
        for (final p in items)
          V31ListCard(
            key: Key('payout-${p.partnerId}'),
            title: p.partnerName,
            trailing: formatTenge(p.netTenge),
            lines: [
              '${s['finPayable']}: ${formatTenge(p.payableTenge)} · ${s['finClawback']}: ${formatTenge(p.clawbackTenge)}',
              '${s['finLegs']}: ${p.legs}',
              if (p.lastAt != null) '${l['op.lastAt']}: ${formatWhen(s.lang, p.lastAt!.toLocal())}',
            ],
            onTap: () => _open(p),
          ),
      ],
    );
  }
}
