import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../finance/finance_api.dart';
import '../amount_format.dart';
import '../finance_display.dart';
import '../localization/loc.dart';
import '../section_layout.dart';
import '../strings.dart';
import 'ops_parts.dart';
import 'payment_card.dart';
import 'server_list.dart';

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
      header: (context, page) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KpiStrip(
            children: [
              financeKpi(
                context,
                'kpi-ref-total',
                l['op.refundsTotal'],
                page == null ? '—' : '${page.total}',
                Icons.replay,
                const Color(0xFF7939E4),
              ),
              financeKpi(
                context,
                'kpi-ref-sum',
                l['op.refundsSum'],
                formatTenge(page?.refundedTenge),
                Icons.money_off_outlined,
                const Color(0xFFF59E0B),
              ),
            ],
          ),
          const SizedBox(height: ZSpace.sm),
          OpsSearch(
            hint: s['finSearchHint'],
            onChanged: (v) => setState(() => _q = v),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: OpsPeriod(
              range: _range,
              onChanged: (v) => setState(() => _range = v),
            ),
          ),
        ],
      ),
      body: (context, page) => Column(
        children: [
          for (final r in page.items)
            OpsRow(
              key: Key('refund-${r.eventId}'),
              title: '${r.orderNumber} · ${r.serviceTitle}',
              trailing: formatTenge(r.amountTenge),
              lines: [
                r.partnerName,
                '${l['op.reason']}: ${(r.reason ?? '').isEmpty ? l['op.noReason'] : r.reason}',
                if ((r.actorName ?? '').isNotEmpty)
                  '${l['op.by']}: ${r.actorName}',
                formatWhen(s.lang, r.createdAt.toLocal()),
              ],
              onTap: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      PaymentCardScreen(api: widget.api, intentId: r.intentId),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
