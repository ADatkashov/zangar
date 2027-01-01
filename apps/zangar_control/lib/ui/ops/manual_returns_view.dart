import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../finance/finance_api.dart';
import '../amount_format.dart';
import '../finance_display.dart';
import '../finance_v31.dart';
import '../localization/loc.dart';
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

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final l = Loc.of(context);
    return ServerList<PaymentReturnPage>(
      key: _list,
      bare: true,
      gutter: v31Gutter(context),
      queryKey: _state ?? '',
      emptyText: l['pay.returns.empty'],
      fetch: (offset, limit) => widget.api.paymentReturns(state: _state, limit: limit, offset: offset),
      total: (p) => p.total,
      count: (p) => p.items.length,
      header: (context, page) {
        final z = ZV31.of(context);
        // The API has no total sum, so it is added up only when every matching return is on the page.
        final sum = page != null && page.total <= page.items.length
            ? page.items.fold<int>(0, (a, r) => a + r.amountTenge)
            : null;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: V31FilterMenu(
                prefix: 'ret-state',
                label: l['pay.filter.state'],
                options: [(null, l['op.statusAll']), for (final st in _states) (st, returnStateLabel(l, st))],
                selected: _state,
                onSelected: (v) => setState(() => _state = v),
              ),
            ),
            const SizedBox(height: 12),
            V31KpiRow(
              children: [
                V31Kpi(
                  key: const Key('kpi-ret-total'),
                  label: l['pay.v31.returnsCount'],
                  value: page == null ? '—' : '${page.total}',
                ),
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
      body: (context, page) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, c) {
              if (!wideTable(context, c.maxWidth)) {
                return Column(
                  children: [
                    for (final r in page.items)
                      V31ListCard(
                        key: Key('return-${r.id}'),
                        title: '№${r.orderNumber}',
                        trailing: formatTenge(r.amountTenge),
                        lines: [
                          r.reason,
                          '${l['pay.returns.requestedBy']}: ${roleLabel(l, r.requestedByRole)}',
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
                  V31Column(l['pay.v31.order'], flex: 3),
                  V31Column(s['finThAmount'], width: 120, end: true),
                  V31Column(l['pay.returns.requestedBy'], flex: 2),
                  V31Column(l['pay.v31.state'], flex: 3),
                  V31Column(l['pay.v31.action'], width: 100),
                ],
                rows: [
                  for (final r in page.items)
                    V31Row(
                      key: Key('return-${r.id}'),
                      onTap: () => _open(r),
                      cells: [
                        V31Cell('№${r.orderNumber}', sub: r.reason, strong: true),
                        V31Cell(formatTenge(r.amountTenge)),
                        V31Cell(roleLabel(l, r.requestedByRole), sub: formatWhen(s.lang, r.createdAt.toLocal())),
                        _tag(l, r),
                        V31Cell(l['pay.rec.open']),
                      ],
                    ),
                ],
              );
            },
          ),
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
    );
  }
}
