import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../finance/finance_api.dart';
import '../amount_format.dart';
import '../finance_display.dart';
import '../kpi_tiles.dart';
import '../localization/loc.dart';
import '../strings.dart';
import '../table/table_kit.dart';
import '../table/table_strings.dart';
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
        KpiTile kpi(
          String key,
          String label,
          String value,
          IconData icon,
          Color tint,
        ) => KpiTile(key: Key(key), label: label, value: value, icon: icon, tint: tint);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            KpiGrid(
              tiles: [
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
          ],
        );
      },
      filters: (context, page) => FilterRow(
        search: OpsSearch(
          key: const Key('fin-search'),
          hint: s['finSearchHint'],
          onChanged: (v) => setState(() => _q = v),
        ),
        filters: [
          OpsPeriod(range: _range, onChanged: (v) => setState(() => _range = v)),
          FilterMenu(
            prefix: 'fin-status',
            label: s['catThStatus'],
            options: [
              (null, l['op.statusAll']),
              for (final st in _statuses) (st, paymentStatusLabel(s, st)),
            ],
            selected: _status,
            onSelected: (v) => setState(() => _status = v),
          ),
        ],
      ),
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

  Widget _table(BuildContext context, Strings s, List<FinancePayment> items) {
    final ts = TableStrings.of(context);
    final z = ZangarColors.of(context);
    return ZTable(
      key: const Key('fin-table'),
      bordered: false,
      columns: [
        ZColumn(ts['when'], 18),
        ZColumn(ts['opType'], 18),
        ZColumn(ts['order'], 22),
        ZColumn(ts['parties'], 24),
        ZColumn(s['finThAmount'], 14),
        ZColumn(s['finThCommission'], 12),
        ZColumn(s['catThStatus'], 16),
        const ZColumn('', 6),
      ],
      rows: [
        for (final p in items)
          ZRow(
            key: Key('payment-${p.intentId}'),
            onTap: () => _open(p),
            cells: [
              CellText(formatWhen(s.lang, p.createdAt.toLocal())),
              Row(
                children: [
                  Icon(Icons.credit_card, size: 18, color: z.muted),
                  const SizedBox(width: ZSpace.xs),
                  Flexible(child: CellText(ts['opPayment'])),
                ],
              ),
              CellText(p.orderNumber, sub: p.serviceTitle, strong: true, color: z.primary),
              CellText('${ts['client']} → ${p.partnerName}'),
              CellText(formatTenge(p.amountTenge), strong: true),
              CellText(formatTenge(p.commissionTenge)),
              ZStatusBadge(kind: paymentStatusKind(p.status), label: paymentStatusLabel(s, p.status)),
              RowMenu(id: 'payment-menu-${p.intentId}', onOpen: () => _open(p)),
            ],
          ),
      ],
    );
  }
}
