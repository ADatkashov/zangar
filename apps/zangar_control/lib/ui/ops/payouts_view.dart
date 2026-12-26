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
import 'server_list.dart';
import '../control_palette.dart';

/// Partner accruals (slots 064/065, refs 018/033). Ledger accruals, not bank transfers: no payout number, bank details,
/// paid-out status or «create payout».
class PayoutsView extends StatefulWidget {
  const PayoutsView({super.key, required this.api});
  final FinanceApi api;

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
      queryKey: (_q, _range),
      emptyText: s['finPayoutsEmpty'],
      fetch: (offset, limit) => widget.api.payouts(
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
            key: const Key('kpi-pay-payable'),
            label: s['finPayable'],
            value: formatTenge(page?.payableTenge),
            icon: Icons.account_balance_outlined,
            tint: controlViolet,
          ),
          KpiTile(
            key: const Key('kpi-pay-clawback'),
            label: s['finClawback'],
            value: formatTenge(page?.clawbackTenge),
            icon: Icons.undo,
            tint: controlAmber,
          ),
          KpiTile(
            key: const Key('kpi-pay-net'),
            label: s['finNet'],
            value: formatTenge(page?.netTenge),
            icon: Icons.check_circle_outline,
            tint: controlGreen,
          ),
        ],
      ),
      filters: (context, page) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilterRow(
            search: OpsSearch(hint: l['op.partner'], onChanged: (v) => setState(() => _q = v)),
            filters: [OpsPeriod(range: _range, onChanged: (v) => setState(() => _range = v))],
          ),
          const SizedBox(height: ZSpace.xs),
          Text(
            l['op.accruals'],
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: ZangarColors.of(context).muted),
          ),
        ],
      ),
      body: (context, page) => LayoutBuilder(
        builder: (context, c) => wideTable(context, c.maxWidth) ? _table(context, page.items) : _cards(context, page.items),
      ),
    );
  }

  void _open(FinancePayout p) => Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (_) => PayoutCardScreen(api: widget.api, partner: p, range: _range),
    ),
  );

  Widget _table(BuildContext context, List<FinancePayout> items) {
    final s = Strings.of(context);
    final l = Loc.of(context);
    final ts = TableStrings.of(context);
    return ZTable(
      bordered: false,
      columns: [
        ZColumn(ts['recipient'], 30),
        ZColumn(s['finPayable'], 18),
        ZColumn(s['finClawback'], 18),
        ZColumn(s['finNet'], 16),
        ZColumn(s['finLegs'], 10),
        ZColumn(l['op.lastAt'], 18),
        const ZColumn('', 6),
      ],
      rows: [
        for (final p in items)
          ZRow(
            key: Key('payout-${p.partnerId}'),
            onTap: () => _open(p),
            cells: [
              CellText(p.partnerName, strong: true),
              CellText(formatTenge(p.payableTenge)),
              CellText(formatTenge(p.clawbackTenge)),
              CellText(formatTenge(p.netTenge), strong: true),
              CellText('${p.legs}'),
              CellText(p.lastAt == null ? '—' : formatWhen(s.lang, p.lastAt!.toLocal())),
              RowMenu(id: 'payout-menu-${p.partnerId}', onOpen: () => _open(p)),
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
          OpsRow(
            key: Key('payout-${p.partnerId}'),
            title: p.partnerName,
            trailing: formatTenge(p.netTenge),
            lines: [
              '${s['finPayable']}: ${formatTenge(p.payableTenge)} · ${s['finClawback']}: ${formatTenge(p.clawbackTenge)}',
              '${s['finLegs']}: ${p.legs}',
              if (p.lastAt != null)
                '${l['op.lastAt']}: ${formatWhen(s.lang, p.lastAt!.toLocal())}',
            ],
            onTap: () => _open(p),
          ),
      ],
    );
  }
}

/// One partner's accrual structure and ledger entries, paged by the server.
class PayoutCardScreen extends StatelessWidget {
  const PayoutCardScreen({
    super.key,
    required this.api,
    required this.partner,
    this.range,
  });
  final FinanceApi api;
  final FinancePayout partner;
  final DateTimeRange? range;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final l = Loc.of(context);
    return OpsPage(
      title: partner.partnerName,
      child: ServerList<FinancePayoutDetail>(
        queryKey: partner.partnerId,
        emptyText: s['finPayoutsEmpty'],
        fetch: (offset, limit) => api.payout(
          partner.partnerId,
          from: range?.start,
          to: range?.end,
          limit: limit,
          offset: offset,
        ),
        total: (d) => d.legsTotal,
        count: (d) => d.legs.length,
        header: (context, page) {
          final p = page?.partner ?? partner;
          return OpsCard(
            title: s['finBreakdown'],
            children: [
              opsFact(context, s['finPayable'], formatTenge(p.payableTenge)),
              opsFact(context, s['finClawback'], formatTenge(p.clawbackTenge)),
              opsFact(context, s['finNet'], formatTenge(p.netTenge)),
              if (range != null)
                opsFact(
                  context,
                  l['op.period'],
                  '${opsDay(range!.start)} – ${opsDay(range!.end)}',
                ),
              Text(
                l['op.accruals'],
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: ZangarColors.of(context).muted),
              ),
            ],
          );
        },
        body: (context, page) => Column(
          children: [
            for (final leg in page.legs)
              OpsRow(
                key: Key('leg-${leg.id}'),
                title: leg.orderNumber,
                trailing:
                    '${leg.kind == 'partner_clawback' ? '− ' : ''}${formatTenge(leg.amountTenge)}',
                lines: [
                  leg.kind == 'partner_clawback'
                      ? s['payKindClawback']
                      : s['payKindPartner'],
                  formatWhen(s.lang, leg.createdAt.toLocal()),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
