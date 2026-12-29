import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../finance/finance_api.dart';
import '../amount_format.dart';
import '../finance_display.dart';
import '../kpi_tiles.dart';
import '../localization/loc.dart';
import '../strings.dart';
import '../table/table_kit.dart';
import 'ops_parts.dart';
import '../v2_list.dart';
import 'payment_card.dart';
import 'server_list.dart';
import '../control_palette.dart';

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
            Padding(
              padding: const EdgeInsets.only(bottom: ZSpace.md),
              child: V2Hero(
                key: const Key('kpi-fin-sum'),
                label: widget.direct ? l['pay.kpi.confirmed'] : s['finPaidIn'],
                value: formatTenge(sum?.capturedTenge),
                note: [
                  _range == null ? s['finAllTime'] : '${formatWhen(s.lang, _range!.start)} – ${formatWhen(s.lang, _range!.end)}',
                  if (widget.direct) l['pay.mode.direct'],
                ].join(' · '),
              ),
            ),
            KpiGrid(
              tiles: [
                kpi('kpi-fin-total', s['finTotal'], sum == null ? '—' : '${sum.payments}', Icons.account_balance_wallet_outlined, controlViolet),
                if (widget.direct)
                  kpi(
                    'kpi-fin-awaiting',
                    l['pay.kpi.awaiting'],
                    sum == null ? '—' : '${sum.awaitingConfirmation}',
                    Icons.hourglass_top,
                    controlViolet,
                  )
                else
                  kpi(
                    'kpi-fin-commission',
                    s['finThCommission'],
                    formatTenge(sum?.commissionTenge),
                    Icons.layers_outlined,
                    controlViolet,
                  ),
                kpi(
                  'kpi-fin-refunds',
                  widget.direct ? l['pay.kpi.returned'] : s['finRefundsSum'],
                  formatTenge(sum?.refundedTenge),
                  Icons.money_off_outlined,
                  controlAmber,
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
      // Control Design V2: one card per operation at every width; the full record opens on tap.
      body: (context, page) => Column(
        children: [
          for (final p in page.items)
            V2Row(
              key: Key('payment-${p.intentId}'),
              leading: const IconTile(icon: Icons.receipt_long_outlined),
              title: '${p.orderNumber} · ${p.serviceTitle}',
              subtitle: [
                formatTenge(p.amountTenge),
                if (!widget.direct) '${s['finThCommission']} ${formatTenge(p.commissionTenge)}',
                p.partnerName,
                if (p.mode == 'direct') _directLine(l, p),
                formatWhen(s.lang, p.createdAt.toLocal()),
              ].where((x) => x.isNotEmpty).join(' · '),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [_badge(l, p), const RowChevron()]),
              onTap: () => _open(p),
            ),
        ],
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
}
