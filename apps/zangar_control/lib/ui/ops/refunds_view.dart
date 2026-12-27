import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../finance/finance_api.dart';
import '../amount_format.dart';
import '../kpi_tiles.dart';
import '../localization/loc.dart';
import '../strings.dart';
import '../table/table_kit.dart';
import '../table/table_strings.dart';
import 'ops_parts.dart';
import 'payment_card.dart';
import 'server_list.dart';
import '../control_palette.dart';

/// Refunds (slot 063): every issued refund with its reason and operator. Refunds have no processing/rejected states, and a
/// new one is issued from the payment card, so there is no create button here.
class RefundsView extends StatefulWidget {
  const RefundsView({super.key, required this.api});
  final FinanceApi api;

  @override
  State<RefundsView> createState() => _RefundsViewState();
}

class _RefundsViewState extends State<RefundsView> {
  String _q = '';
  DateTimeRange? _range;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final l = Loc.of(context);
    return ServerList<FinanceRefundPage>(
      queryKey: (_q, _range),
      emptyText: l['op.refundsEmpty'],
      fetch: (offset, limit) => widget.api.refunds(
        q: _q,
        from: _range?.start,
        to: _range?.end,
        limit: limit,
        offset: offset,
      ),
      total: (p) => p.total,
      count: (p) => p.items.length,
      header: (context, page) => KpiGrid(
        tiles: [
          KpiTile(
            key: const Key('kpi-ref-total'),
            label: l['op.refundsTotal'],
            value: page == null ? '—' : '${page.total}',
            icon: Icons.replay,
            tint: controlViolet,
          ),
          KpiTile(
            key: const Key('kpi-ref-sum'),
            label: l['op.refundsSum'],
            value: formatTenge(page?.refundedTenge),
            icon: Icons.money_off_outlined,
            tint: controlAmber,
          ),
        ],
      ),
      filters: (context, page) => FilterRow(
        search: OpsSearch(hint: s['finSearchHint'], onChanged: (v) => setState(() => _q = v)),
        filters: [OpsPeriod(range: _range, onChanged: (v) => setState(() => _range = v))],
      ),
      body: (context, page) => LayoutBuilder(
        builder: (context, c) => wideTable(context, c.maxWidth) ? _table(context, page.items) : _cards(context, page.items),
      ),
    );
  }

  void _open(FinanceRefund r) => Navigator.of(context).push<void>(
    MaterialPageRoute<void>(builder: (_) => PaymentCardScreen(api: widget.api, intentId: r.intentId)),
  );

  Widget _table(BuildContext context, List<FinanceRefund> items) {
    final s = Strings.of(context);
    final l = Loc.of(context);
    final ts = TableStrings.of(context);
    return ZTable(
      bordered: false,
      columns: [
        ZColumn(ts['when'], 18),
        ZColumn(ts['order'], 22),
        ZColumn(s['spThCompany'], 22),
        ZColumn(l['op.reason'], 24),
        ZColumn(l['op.by'], 16),
        ZColumn(s['finThAmount'], 14),
        const ZColumn('', 6),
      ],
      rows: [
        for (final r in items)
          ZRow(
            key: Key('refund-${r.eventId}'),
            onTap: () => _open(r),
            cells: [
              CellText(formatWhen(s.lang, r.createdAt.toLocal())),
              CellText(r.orderNumber, sub: r.serviceTitle, strong: true, color: ZangarColors.of(context).primary),
              CellText(r.partnerName),
              CellText((r.reason ?? '').isEmpty ? l['op.noReason'] : r.reason!),
              CellText((r.actorName ?? '').isEmpty ? '—' : r.actorName!),
              CellText(formatTenge(r.amountTenge), strong: true),
              RowMenu(id: 'refund-menu-${r.eventId}', onOpen: () => _open(r)),
            ],
          ),
      ],
    );
  }

  Widget _cards(BuildContext context, List<FinanceRefund> items) {
    final s = Strings.of(context);
    final l = Loc.of(context);
    return Column(
      children: [
        for (final r in items)
          OpsRow(
            key: Key('refund-${r.eventId}'),
            title: '${r.orderNumber} · ${r.serviceTitle}',
            trailing: formatTenge(r.amountTenge),
            lines: [
              r.partnerName,
              '${l['op.reason']}: ${(r.reason ?? '').isEmpty ? l['op.noReason'] : r.reason}',
              if ((r.actorName ?? '').isNotEmpty) '${l['op.by']}: ${r.actorName}',
              formatWhen(s.lang, r.createdAt.toLocal()),
            ],
            onTap: () => _open(r),
          ),
      ],
    );
  }
}
