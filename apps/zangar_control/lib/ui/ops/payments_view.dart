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

const _statuses = [
  'succeeded',
  'partially_refunded',
  'refunded',
  'processing',
  'created',
  'failed',
  'cancelled',
];

/// Payments (slot 061, ref 096): server filters, pagination and totals over every matching row.
class PaymentsView extends StatefulWidget {
  const PaymentsView({super.key, required this.api});
  final FinanceApi api;

  @override
  State<PaymentsView> createState() => _PaymentsViewState();
}

class _PaymentsViewState extends State<PaymentsView> {
  final _list = GlobalKey<ServerListState<FinancePaymentPage>>();
  String? _status;
  String _q = '';
  DateTimeRange? _range;

  Future<void> _open(FinancePayment p) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) =>
            PaymentCardScreen(api: widget.api, intentId: p.intentId),
      ),
    );
    if (mounted) {
      await _list.currentState
          ?.reload(); // a refund changes the row and the totals
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final l = Loc.of(context);
    return ServerList<FinancePaymentPage>(
      key: _list,
      queryKey: (_status, _q, _range),
      emptyText: s['finEmpty'],
      fetch: (offset, limit) => widget.api.payments(
        status: _status,
        q: _q,
        from: _range?.start,
        to: _range?.end,
        limit: limit,
        offset: offset,
      ),
      total: (p) => p.total,
      count: (p) => p.items.length,
      header: (context, page) {
        final sum = page?.summary;
        Widget kpi(
          String key,
          String label,
          String value,
          IconData icon,
          Color tint,
        ) => financeKpi(context, key, label, value, icon, tint);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            KpiStrip(
              children: [
                kpi(
                  'kpi-fin-total',
                  s['finTotal'],
                  sum == null ? '—' : '${sum.payments}',
                  Icons.account_balance_wallet_outlined,
                  const Color(0xFF7939E4),
                ),
                kpi(
                  'kpi-fin-sum',
                  s['finPaidIn'],
                  formatTenge(sum?.capturedTenge),
                  Icons.payments_outlined,
                  const Color(0xFF2FA46E),
                ),
                kpi(
                  'kpi-fin-commission',
                  s['finThCommission'],
                  formatTenge(sum?.commissionTenge),
                  Icons.layers_outlined,
                  const Color(0xFF7939E4),
                ),
                kpi(
                  'kpi-fin-refunds',
                  s['finRefundsSum'],
                  formatTenge(sum?.refundedTenge),
                  Icons.money_off_outlined,
                  const Color(0xFFF59E0B),
                ),
              ],
            ),
            const SizedBox(height: ZSpace.sm),
            OpsSearch(
              key: const Key('fin-search'),
              hint: s['finSearchHint'],
              onChanged: (v) => setState(() => _q = v),
            ),
            const SizedBox(height: ZSpace.xs),
            OpsChips(
              keyPrefix: 'fin-status',
              options: [
                (null, l['op.statusAll']),
                for (final st in _statuses) (st, paymentStatusLabel(s, st)),
              ],
              selected: _status,
              onSelected: (v) => setState(() => _status = v),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: OpsPeriod(
                range: _range,
                onChanged: (v) => setState(() => _range = v),
              ),
            ),
          ],
        );
      },
      body: (context, page) => LayoutBuilder(
        builder: (context, c) =>
            c.maxWidth >= 700 &&
                MediaQuery.textScalerOf(context).scale(16) <= 20
            ? _table(context, s, page.items)
            : Column(
                children: [
                  for (final p in page.items)
                    OpsRow(
                      key: Key('payment-${p.intentId}'),
                      title: '${p.orderNumber} · ${p.serviceTitle}',
                      trailing: formatTenge(p.amountTenge),
                      lines: [
                        p.partnerName,
                        formatWhen(s.lang, p.createdAt.toLocal()),
                      ],
                      badge: ZStatusBadge(
                        kind: paymentStatusKind(p.status),
                        label: paymentStatusLabel(s, p.status),
                      ),
                      onTap: () => _open(p),
                    ),
                ],
              ),
      ),
    );
  }

  Widget _table(BuildContext context, Strings s, List<FinancePayment> items) =>
      Column(
        key: const Key('fin-table'),
        children: [
          Row(
            children: [
              financeHeading(context, s['catThCreated'], 18),
              financeHeading(context, s['ordersThNumber'], 14),
              financeHeading(context, s['catThService'], 26),
              financeHeading(context, s['spThCompany'], 20),
              financeHeading(context, s['finThAmount'], 14),
              financeHeading(context, s['finThCommission'], 12),
              financeHeading(context, s['catThStatus'], 16),
            ],
          ),
          const Divider(),
          for (final p in items)
            InkWell(
              key: Key('payment-${p.intentId}'),
              onTap: () => _open(p),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    financeCell(
                      context,
                      formatWhen(s.lang, p.createdAt.toLocal()),
                      18,
                    ),
                    financeCell(
                      context,
                      p.orderNumber,
                      14,
                      weight: FontWeight.w600,
                    ),
                    financeCell(context, p.serviceTitle, 26),
                    financeCell(context, p.partnerName, 20),
                    financeCell(
                      context,
                      formatTenge(p.amountTenge),
                      14,
                      weight: FontWeight.w600,
                    ),
                    financeCell(context, formatTenge(p.commissionTenge), 12),
                    Expanded(
                      flex: 16,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: ZStatusBadge(
                          kind: paymentStatusKind(p.status),
                          label: paymentStatusLabel(s, p.status),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      );
}
