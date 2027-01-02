import 'package:material_ui/material_ui.dart';

import '../../finance/finance_api.dart';
import '../amount_format.dart';
import '../finance_v31.dart';
import '../localization/loc.dart';
import '../strings.dart';
import '../table/table_kit.dart' show wideTable;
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
      bare: true,
      gutter: v31Gutter(context),
      queryKey: (_q, _range),
      emptyText: l['op.refundsEmpty'],
      fetch: (offset, limit) =>
          widget.api.refunds(q: _q, from: _range?.start, to: _range?.end, limit: limit, offset: offset),
      total: (p) => p.total,
      count: (p) => p.items.length,
      header: (context, page) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, c) => Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                V31Period(range: _range, onChanged: (v) => setState(() => _range = v)),
                SizedBox(
                  width: c.maxWidth >= 600 ? 240 : c.maxWidth,
                  child: OpsSearch(hint: s['finSearchHint'], onChanged: (v) => setState(() => _q = v)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          V31KpiRow(
            children: [
              V31Kpi(
                key: const Key('kpi-ref-total'),
                label: l['op.refundsTotal'],
                value: page == null ? '—' : '${page.total}',
              ),
              V31Kpi(key: const Key('kpi-ref-sum'), label: l['op.refundsSum'], value: formatTenge(page?.refundedTenge)),
            ],
          ),
        ],
      ),
      body: (context, page) => LayoutBuilder(
        builder: (context, c) =>
            wideTable(context, c.maxWidth) ? _table(context, page.items) : _cards(context, page.items),
      ),
    );
  }

  void _open(FinanceRefund r) => Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (_) => PaymentCardScreen(api: widget.api, intentId: r.intentId),
    ),
  );

  Widget _table(BuildContext context, List<FinanceRefund> items) {
    final s = Strings.of(context);
    final l = Loc.of(context);
    return V31Table(
      columns: [
        V31Column(l['pay.v31.order'], flex: 3),
        V31Column(s['spThCompany'], flex: 2),
        V31Column(s['finThAmount'], width: 120, end: true),
        V31Column(l['op.reason'], flex: 3),
        V31Column(l['op.by'], flex: 2),
        V31Column(l['pay.v31.action'], width: 100),
      ],
      rows: [
        for (final r in items)
          V31Row(
            key: Key('refund-${r.eventId}'),
            onTap: () => _open(r),
            cells: [
              V31Cell(
                '№${r.orderNumber} · ${r.serviceTitle}',
                sub: formatWhen(s.lang, r.createdAt.toLocal()),
                strong: true,
              ),
              V31Cell(r.partnerName),
              V31Cell(formatTenge(r.amountTenge)),
              V31Cell((r.reason ?? '').isEmpty ? l['op.noReason'] : r.reason!),
              V31Cell((r.actorName ?? '').isEmpty ? '—' : r.actorName!),
              V31Cell(l['pay.rec.open']),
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
          V31ListCard(
            key: Key('refund-${r.eventId}'),
            title: '№${r.orderNumber} · ${r.serviceTitle}',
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
