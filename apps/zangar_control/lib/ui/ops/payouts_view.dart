import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../finance/finance_api.dart';
import '../amount_format.dart';
import '../finance_display.dart';
import '../localization/loc.dart';
import '../section_layout.dart';
import '../strings.dart';
import 'ops_parts.dart';
import 'server_list.dart';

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
      header: (context, page) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KpiStrip(
            children: [
              financeKpi(
                context,
                'kpi-pay-payable',
                s['finPayable'],
                formatTenge(page?.payableTenge),
                Icons.account_balance_outlined,
                const Color(0xFF7939E4),
              ),
              financeKpi(
                context,
                'kpi-pay-clawback',
                s['finClawback'],
                formatTenge(page?.clawbackTenge),
                Icons.undo,
                const Color(0xFFF59E0B),
              ),
              financeKpi(
                context,
                'kpi-pay-net',
                s['finNet'],
                formatTenge(page?.netTenge),
                Icons.check_circle_outline,
                const Color(0xFF2FA46E),
              ),
            ],
          ),
          const SizedBox(height: ZSpace.sm),
          OpsSearch(
            hint: l['op.partner'],
            onChanged: (v) => setState(() => _q = v),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: OpsPeriod(
              range: _range,
              onChanged: (v) => setState(() => _range = v),
            ),
          ),
          Text(
            l['op.accruals'],
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: ZangarColors.of(context).muted),
          ),
        ],
      ),
      body: (context, page) => Column(
        children: [
          for (final p in page.items)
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
              onTap: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => PayoutCardScreen(
                    api: widget.api,
                    partner: p,
                    range: _range,
                  ),
                ),
              ),
            ),
        ],
      ),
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
