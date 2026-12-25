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
  const PaymentsView({super.key, required this.api, this.direct = false, this.initialStatus});
  final FinanceApi api;

  /// The platform is in direct mode: no commission to show, confirmations matter.
  final bool direct;
  final String? initialStatus;

  @override
  State<PaymentsView> createState() => _PaymentsViewState();
}

class _PaymentsViewState extends State<PaymentsView> {
  final _list = GlobalKey<ServerListState<FinancePaymentPage>>();
  late String? _status = widget.initialStatus;
  String? _mode;
  String? _method;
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
      queryKey: (_status, _mode, _method, _q, _range),
      emptyText: s['finEmpty'],
      fetch: (offset, limit) => widget.api.payments(
        status: _status,
        mode: _mode,
        method: _method,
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
                  widget.direct ? l['pay.kpi.confirmed'] : s['finPaidIn'],
                  formatTenge(sum?.capturedTenge),
                  Icons.payments_outlined,
                  const Color(0xFF2FA46E),
                ),
                if (widget.direct)
                  kpi(
                    'kpi-fin-awaiting',
                    l['pay.kpi.awaiting'],
                    sum == null ? '—' : '${sum.awaitingConfirmation}',
                    Icons.hourglass_top,
                    const Color(0xFF7939E4),
                  )
                else
                  kpi(
                    'kpi-fin-commission',
                    s['finThCommission'],
                    formatTenge(sum?.commissionTenge),
                    Icons.layers_outlined,
                    const Color(0xFF7939E4),
                  ),
                kpi(
                  'kpi-fin-refunds',
                  widget.direct ? l['pay.kpi.returned'] : s['finRefundsSum'],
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
              for (final st in _statuses) (st, directAwareStatus(l, st, mode: widget.direct ? 'direct' : null)),
            ],
            selected: _status,
            onSelected: (v) => setState(() => _status = v),
          ),
          FilterMenu(
            prefix: 'fin-mode',
            label: l['pay.filter.mode'],
            options: [
              (null, l['pay.filter.allModes']),
              ('direct', l['pay.mode.direct']),
              ('online', l['pay.mode.online']),
            ],
            selected: _mode,
            onSelected: (v) => setState(() => _mode = v),
          ),
          FilterMenu(
            prefix: 'fin-method',
            label: l['pay.filter.method'],
            options: [
              (null, l['pay.filter.allMethods']),
              for (final m in paymentMethods) (m, methodLabel(l, m)),
            ],
            selected: _method,
            onSelected: (v) => setState(() => _method = v),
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
                        if (p.mode == 'direct') _directLine(l, p),
                        formatWhen(s.lang, p.createdAt.toLocal()),
                      ],
                      badge: _badge(l, p),
                      onTap: () => _open(p),
                    ),
                ],
              ),
      ),
    );
  }

  Widget _badge(Loc l, FinancePayment p) => ZStatusBadge(
    kind: paymentStatusKind(p.status),
    label: directAwareStatus(l, p.status, mode: p.mode, confirmedByRole: p.confirmedByRole),
  );

  String _directLine(Loc l, FinancePayment p) => [
    if (p.method != null) methodLabel(l, p.method!),
    if (p.openReturns > 0) '${l['pay.openReturns']}: ${p.openReturns}',
  ].join(' · ');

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
        ZColumn(widget.direct ? Loc.of(context)['pay.filter.method'] : s['finThCommission'], widget.direct ? 16 : 12),
        ZColumn(s['catThStatus'], widget.direct ? 26 : 16),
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
              widget.direct
                  ? CellText(
                      p.method == null ? '—' : methodLabel(Loc.of(context), p.method!),
                      sub: p.openReturns > 0 ? '${Loc.of(context)['pay.openShort']}: ${p.openReturns}' : null,
                    )
                  : CellText(formatTenge(p.commissionTenge)),
              _badge(Loc.of(context), p),
              RowMenu(id: 'payment-menu-${p.intentId}', onOpen: () => _open(p)),
            ],
          ),
      ],
    );
  }
}
