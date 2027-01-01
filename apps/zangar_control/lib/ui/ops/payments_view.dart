import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../finance/finance_api.dart';
import '../amount_format.dart';
import '../finance_display.dart';
import '../finance_v31.dart';
import '../localization/loc.dart';
import '../strings.dart';
import '../table/table_kit.dart' show wideTable;
import 'ops_parts.dart';
import 'payment_card.dart';
import 'payment_panel.dart';
import 'refund_dialog.dart';
import 'server_list.dart';

const _statuses = ['succeeded', 'partially_refunded', 'refunded', 'processing', 'created', 'failed', 'cancelled'];

/// The status tag tone of a payment.
ZV31Tone paymentTone(String status) => switch (status) {
  'succeeded' => ZV31Tone.success,
  'failed' || 'cancelled' => ZV31Tone.danger,
  'partially_refunded' => ZV31Tone.warning,
  'refunded' => ZV31Tone.neutral,
  _ => ZV31Tone.info,
};

/// Payments (frame 127:247052): server filters, pagination and totals over every matching row. On a wide window a row
/// opens the side panel; elsewhere it opens the payment card.
class PaymentsView extends StatefulWidget {
  const PaymentsView({super.key, required this.api, this.direct = false, this.initialStatus, this.actions = const []});
  final FinanceApi api;

  /// The platform is in direct mode: no commission to show, confirmations matter.
  final bool direct;
  final String? initialStatus;

  /// Export and refresh, drawn with the filters on a wide window.
  final List<Widget> actions;

  @override
  State<PaymentsView> createState() => _PaymentsViewState();
}

class _PaymentsViewState extends State<PaymentsView> {
  static const _panelFrom = 1000.0;

  final _list = GlobalKey<ServerListState<FinancePaymentPage>>();

  /// Unanswered refunds of the panel: a retry has to repeat the same key.
  final _attempts = <String, RefundAttempt>{};
  late String? _status = widget.initialStatus;
  String? _mode;
  String? _method;
  String _q = '';
  DateTimeRange? _range;
  String? _selected;

  Future<void> _open(String intentId) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PaymentCardScreen(api: widget.api, intentId: intentId),
      ),
    );
    if (mounted) {
      await _list.currentState?.reload(); // a refund changes the row and the totals
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final panelFits = bounds.maxWidth >= _panelFrom && MediaQuery.textScalerOf(context).scale(16) <= 20;
      final selected = panelFits ? _selected : null;
      final gutter = v31Gutter(context);
      final table = Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: _listView(context, panelFits)),
          if (selected != null)
            Padding(
              padding: EdgeInsetsDirectional.only(end: gutter, bottom: 16),
              child: SizedBox(
                width: 300,
                child: PaymentPanel(
                  key: ValueKey(selected),
                  api: widget.api,
                  intentId: selected,
                  attempt: _attempts.putIfAbsent(selected, RefundAttempt.new),
                  onClose: () => setState(() => _selected = null),
                  onOpenCard: () => _open(selected),
                  onChanged: () => _list.currentState?.reload(),
                ),
              ),
            ),
        ],
      );
      if (!panelFits) return table;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(padding: EdgeInsets.fromLTRB(gutter, 12, gutter, 0), child: _top(context)),
          Expanded(child: table),
        ],
      );
    },
  );

  Widget _top(BuildContext context) {
    final l = Loc.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _toolbar(context),
        const SizedBox(height: 12),
        if (widget.direct) ...[
          V31Banner(title: l['pay.v31.bannerTitle'], body: l['pay.v31.bannerBody']),
          const SizedBox(height: 16),
        ],
      ],
    );
  }

  Widget _listView(BuildContext context, bool panelFits) {
    final s = Strings.of(context);
    final l = Loc.of(context);
    return ServerList<FinancePaymentPage>(
      key: _list,
      bare: true,
      gutter: v31Gutter(context),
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
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!panelFits) _top(context),
            V31KpiRow(
              children: [
                V31Kpi(
                  key: const Key('kpi-fin-total'),
                  label: s['finTotal'],
                  value: sum == null ? '—' : '${sum.payments}',
                ),
                V31Kpi(
                  key: const Key('kpi-fin-sum'),
                  label: widget.direct ? l['pay.kpi.confirmed'] : s['finPaidIn'],
                  value: formatTenge(sum?.capturedTenge),
                ),
                V31Kpi(
                  key: const Key('kpi-fin-refunds'),
                  label: widget.direct ? l['pay.kpi.returned'] : s['finRefundsSum'],
                  value: formatTenge(sum?.refundedTenge),
                ),
                if (widget.direct)
                  V31Kpi(
                    key: const Key('kpi-fin-awaiting'),
                    label: l['pay.kpi.awaiting'],
                    value: sum == null ? '—' : '${sum.awaitingConfirmation}',
                  )
                else
                  V31Kpi(
                    key: const Key('kpi-fin-commission'),
                    label: s['finThCommission'],
                    value: formatTenge(sum?.commissionTenge),
                  ),
                V31Kpi(
                  key: const Key('kpi-fin-errors'),
                  label: l['pay.v31.errors'],
                  value: sum == null ? '—' : '${sum.byStatus['failed'] ?? 0}',
                  danger: (sum?.byStatus['failed'] ?? 0) > 0,
                ),
              ],
            ),
            const SizedBox(height: 12),
            V31Note(l['pay.v31.countersNote']),
          ],
        );
      },
      body: (context, page) => LayoutBuilder(
        builder: (context, c) => wideTable(context, c.maxWidth)
            ? _table(context, page.items, panelFits)
            : Column(children: [for (final p in page.items) _card(context, p)]),
      ),
    );
  }

  Widget _toolbar(BuildContext context) {
    final s = Strings.of(context);
    final l = Loc.of(context);
    return LayoutBuilder(
      builder: (context, c) => Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          V31FilterMenu(
            prefix: 'fin-status',
            label: s['catThStatus'],
            options: [
              (null, l['op.statusAll']),
              for (final st in _statuses) (st, directAwareStatus(l, st, mode: widget.direct ? 'direct' : null)),
            ],
            selected: _status,
            onSelected: (v) => setState(() => _status = v),
          ),
          V31Period(range: _range, onChanged: (v) => setState(() => _range = v)),
          V31FilterMenu(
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
          V31FilterMenu(
            prefix: 'fin-method',
            label: l['pay.filter.method'],
            options: [(null, l['pay.filter.allMethods']), for (final m in paymentMethods) (m, methodLabel(l, m))],
            selected: _method,
            onSelected: (v) => setState(() => _method = v),
          ),
          SizedBox(
            width: c.maxWidth >= 600 ? 220 : c.maxWidth,
            child: OpsSearch(
              key: const Key('fin-search'),
              hint: s['finSearchHint'],
              onChanged: (v) => setState(() => _q = v),
            ),
          ),
          ...widget.actions,
        ],
      ),
    );
  }

  Widget _table(BuildContext context, List<FinancePayment> items, bool panelFits) {
    final s = Strings.of(context);
    final l = Loc.of(context);
    return V31Table(
      columns: [
        V31Column(l['pay.v31.order']),
        V31Column(l['pay.v31.date'], width: 134),
        V31Column(l['pay.filter.mode'], width: 104),
        V31Column(s['finThAmount'], width: 110, end: true),
        V31Column(s['catThStatus'], width: 210),
      ],
      rows: [
        for (final p in items)
          V31Row(
            key: Key('payment-${p.intentId}'),
            selected: panelFits && _selected == p.intentId,
            onTap: () => panelFits ? setState(() => _selected = p.intentId) : _open(p.intentId),
            cells: [
              V31Cell('№${p.orderNumber} · ${p.serviceTitle}', sub: _under(l, p), strong: true),
              V31Cell(formatWhen(s.lang, p.createdAt.toLocal())),
              V31Cell(
                p.mode == 'direct' ? l['pay.v31.direct'] : l['pay.mode.online'],
                sub: p.method == null ? null : methodLabel(l, p.method!),
              ),
              V31Cell(
                formatTenge(p.amountTenge),
                sub: widget.direct ? null : '${s['finThCommission']} ${formatTenge(p.commissionTenge)}',
              ),
              _tag(l, p),
            ],
          ),
      ],
    );
  }

  Widget _card(BuildContext context, FinancePayment p) {
    final s = Strings.of(context);
    final l = Loc.of(context);
    return V31ListCard(
      key: Key('payment-${p.intentId}'),
      title: '№${p.orderNumber} · ${p.serviceTitle}',
      trailing: formatTenge(p.amountTenge),
      lines: [
        _under(l, p),
        [
          formatWhen(s.lang, p.createdAt.toLocal()),
          if (p.mode == 'direct') l['pay.v31.direct'],
          if (p.method != null) methodLabel(l, p.method!),
        ].join(' · '),
        if (!widget.direct) '${s['finThCommission']} ${formatTenge(p.commissionTenge)}',
      ],
      tag: _tag(l, p),
      onTap: () => _open(p.intentId),
    );
  }

  Widget _tag(Loc l, FinancePayment p) => ZV31StatusTag(
    directAwareStatus(l, p.status, mode: p.mode, confirmedByRole: p.confirmedByRole),
    tone: paymentTone(p.status),
  );

  String _under(Loc l, FinancePayment p) => [
    p.partnerName,
    if (p.openReturns > 0) '${l['pay.openReturns']}: ${p.openReturns}',
  ].where((x) => x.isNotEmpty).join(' · ');
}
