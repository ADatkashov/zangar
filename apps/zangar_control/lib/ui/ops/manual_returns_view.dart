import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../finance/finance_api.dart';
import '../amount_format.dart';
import '../finance_display.dart';
import '../finance_v31.dart';
import '../localization/loc.dart';
import '../review_range_button.dart' show reviewRangeFrom, reviewRangeTo;
import '../strings.dart';
import '../table/table_kit.dart' show wideTable;
import 'payment_card.dart';
import 'server_list.dart';

const _states = ['requested', 'sent', 'confirmed', 'rejected', 'cancelled'];

/// Manual returns of direct payments (frame 127:250413). Actions live on the payment card, where the history is visible.
class ManualReturnsView extends StatefulWidget {
  const ManualReturnsView({super.key, required this.api, this.initialState, this.direct = false});

  /// Direct mode: these are the only refunds, which the frame says under the table.
  final bool direct;
  final FinanceApi api;
  final String? initialState;

  @override
  State<ManualReturnsView> createState() => _ManualReturnsViewState();
}

class _ManualReturnsViewState extends State<ManualReturnsView> {
  final _list = GlobalKey<ServerListState<PaymentReturnPage>>();
  late String? _state = widget.initialState;
  DateTimeRange? _range;

  /// A server without the period filter also sends no sum: its unfiltered list is not shown as the period's.
  bool _periodIgnored(PaymentReturnPage? page) => _range != null && page != null && page.totalAmountTenge == null;

  Future<void> _open(PaymentReturn r) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PaymentCardScreen(api: widget.api, intentId: r.intentId),
      ),
    );
    if (mounted) await _list.currentState?.reload();
  }

  Widget _tag(Loc l, PaymentReturn r) => ZV31StatusTag(
    returnStateLabel(l, r.state),
    tone: switch (r.state) {
      'confirmed' => ZV31Tone.success,
      'rejected' => ZV31Tone.danger,
      'cancelled' => ZV31Tone.neutral,
      'requested' => ZV31Tone.info,
      _ => ZV31Tone.warning,
    },
  );

  /// `№Z-101062 · Мелкий ремонт`, as the frame titles a row. The client's name is not in the contract.
  String _order(PaymentReturn r) => ['№${r.orderNumber}', ?r.serviceTitle].join(' · ');

  /// The operator's name; a return the business asked for has none, so the role stands in.
  String _requester(Loc l, PaymentReturn r) => r.requestedByName ?? roleLabel(l, r.requestedByRole);

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final l = Loc.of(context);
    return ServerList<PaymentReturnPage>(
      key: _list,
      bare: true,
      gutter: v31Gutter(context),
      queryKey: (_state, _range),
      emptyText: l['pay.returns.empty'],
      fetch: (offset, limit) =>
          widget.api.paymentReturns(state: _state, from: reviewRangeFrom(_range), to: reviewRangeTo(_range), limit: limit, offset: offset),
      total: (p) => p.total,
      count: (p) => p.items.length,
      header: (context, page) {
        final z = ZV31.of(context);
        // A server without the total: it is added up only when every matching return is on the page.
        final known = _periodIgnored(page) ? null : page;
        final sum =
            known?.totalAmountTenge ?? (known != null && known.total <= known.items.length ? known.items.fold<int>(0, (a, r) => a + r.amountTenge) : null);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                V31FilterMenu(
                  prefix: 'ret-state',
                  label: l['pay.filter.state'],
                  options: [(null, l['op.statusAll']), for (final st in _states) (st, returnStateLabel(l, st))],
                  selected: _state,
                  onSelected: (v) => setState(() => _state = v),
                ),
                V31Period(range: _range, onChanged: (v) => setState(() => _range = v)),
              ],
            ),
            const SizedBox(height: 12),
            V31KpiRow(
              children: [
                V31Kpi(key: const Key('kpi-ret-total'), label: l['pay.v31.returnsCount'], value: known == null ? '—' : '${known.total}'),
                V31Kpi(key: const Key('kpi-ret-sum'), label: l['pay.v31.returnsSum'], value: formatTenge(sum)),
              ],
            ),
            const SizedBox(height: 16),
            Semantics(
              header: true,
              child: Text(l['pay.v31.manualReturns'], style: ZV31Text.subtitle.copyWith(color: z.ink)),
            ),
          ],
        );
      },
      footer: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.direct) ...[
            const SizedBox(height: 16),
            Text(l['pay.v31.paymentRefunds'], style: ZV31Text.subtitle.copyWith(color: ZV31.of(context).ink)),
            const SizedBox(height: 8),
            V31Note(l['pay.v31.paymentRefundsDirect']),
          ],
          const SizedBox(height: 12),
          V31Note(l['pay.notice']),
        ],
      ),
      body: (context, page) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_periodIgnored(page))
            V31Note(l['pay.v31.periodIgnored'], key: const Key('ret-period-ignored'))
          else
            LayoutBuilder(
              builder: (context, c) {
                if (!wideTable(context, c.maxWidth)) {
                  return Column(
                    children: [
                      for (final r in page.items)
                        V31ListCard(
                          key: Key('return-${r.id}'),
                          title: _order(r),
                          trailing: formatTenge(r.amountTenge),
                          lines: [
                            r.partnerName ?? '',
                            r.reason,
                            '${l['pay.returns.requestedBy']}: ${_requester(l, r)}',
                            formatWhen(s.lang, r.createdAt.toLocal()),
                          ],
                          tag: _tag(l, r),
                          onTap: () => _open(r),
                        ),
                    ],
                  );
                }
                return V31Table(
                  columns: [
                    V31Column(l['pay.v31.order'], flex: 4),
                    V31Column(l['pay.v31.company'], flex: 4),
                    V31Column(s['finThAmount'], width: 120, end: true),
                    V31Column(l['pay.returns.requestedBy'], flex: 3),
                    V31Column(l['pay.v31.state'], flex: 7),
                    V31Column(l['pay.v31.action'], width: 140),
                  ],
                  rows: [
                    for (final r in page.items)
                      V31Row(
                        key: Key('return-${r.id}'),
                        onTap: () => _open(r),
                        cells: [
                          V31Cell(_order(r), strong: true),
                          V31Cell(r.partnerName ?? '—'),
                          V31Cell(formatTenge(r.amountTenge)),
                          V31Cell(_requester(l, r)),
                          _tag(l, r),
                          V31Cell(l['pay.rec.open']),
                        ],
                      ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}
