import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../finance/finance_api.dart';
import '../amount_format.dart';
import '../finance_display.dart';
import '../localization/loc.dart';
import '../strings.dart';
import '../table/table_kit.dart';
import '../table/table_strings.dart';
import 'ops_parts.dart';
import 'payment_card.dart';
import 'server_list.dart';

const _states = ['requested', 'sent', 'confirmed', 'rejected', 'cancelled'];

/// Manual returns of direct payments. Actions live on the payment card, where the history is visible.
class ManualReturnsView extends StatefulWidget {
  const ManualReturnsView({super.key, required this.api, this.initialState});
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
      MaterialPageRoute<void>(builder: (_) => PaymentCardScreen(api: widget.api, intentId: r.intentId)),
    );
    if (mounted) await _list.currentState?.reload();
  }

  Widget _badge(Loc l, PaymentReturn r) =>
      ZStatusBadge(kind: returnStateKind(r.state), label: returnStateLabel(l, r.state));

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final l = Loc.of(context);
    return ServerList<PaymentReturnPage>(
      key: _list,
      queryKey: _state ?? '',
      emptyText: l['pay.returns.empty'],
      fetch: (offset, limit) => widget.api.paymentReturns(state: _state, limit: limit, offset: offset),
      total: (p) => p.total,
      count: (p) => p.items.length,
      header: (context, page) => Text(
        l['pay.notice'],
        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).muted),
      ),
      filters: (context, page) => Align(
        alignment: AlignmentDirectional.centerStart,
        child: FilterMenu(
          prefix: 'ret-state',
          label: l['pay.filter.state'],
          options: [
            (null, l['op.statusAll']),
            for (final st in _states) (st, returnStateLabel(l, st)),
          ],
          selected: _state,
          onSelected: (v) => setState(() => _state = v),
        ),
      ),
      body: (context, page) => LayoutBuilder(
        builder: (context, c) {
          if (!wideTable(context, c.maxWidth)) {
            return Column(
              children: [
                for (final r in page.items)
                  OpsRow(
                    key: Key('return-${r.id}'),
                    title: r.orderNumber,
                    trailing: formatTenge(r.amountTenge),
                    lines: [
                      r.reason,
                      '${l['pay.returns.requestedBy']}: ${roleLabel(l, r.requestedByRole)}',
                      formatWhen(s.lang, r.createdAt.toLocal()),
                    ],
                    badge: _badge(l, r),
                    onTap: () => _open(r),
                  ),
              ],
            );
          }
          final ts = TableStrings.of(context);
          return ZTable(
            bordered: false,
            columns: [
              ZColumn(ts['when'], 18),
              ZColumn(ts['order'], 16),
              ZColumn(l['op.reason'], 26),
              ZColumn(l['pay.returns.requestedBy'], 16),
              ZColumn(s['finThAmount'], 14),
              ZColumn(s['catThStatus'], 26),
              const ZColumn('', 6),
            ],
            rows: [
              for (final r in page.items)
                ZRow(
                  key: Key('return-${r.id}'),
                  onTap: () => _open(r),
                  cells: [
                    CellText(formatWhen(s.lang, r.createdAt.toLocal())),
                    CellText(r.orderNumber, strong: true, color: ZangarColors.of(context).primary),
                    CellText(r.reason),
                    CellText(roleLabel(l, r.requestedByRole)),
                    CellText(formatTenge(r.amountTenge), strong: true),
                    _badge(l, r),
                    RowMenu(id: 'return-menu-${r.id}', onOpen: () => _open(r)),
                  ],
                ),
            ],
          );
        },
      ),
    );
  }
}
