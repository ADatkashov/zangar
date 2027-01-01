import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_api.dart';
import 'amount_format.dart';
import 'localization/orders_v31_loc.dart';
import 'localization/wire_strings.dart';
import 'order_presentation.dart';
import 'order_v31.dart';
import 'strings.dart';

/// Estimate and extra works (slot 041, ref-001). Control reads the specialist's estimate: adding or saving lines is not a
/// Control action, so no such controls are drawn.
class OrderEstimateTab extends StatelessWidget {
  const OrderEstimateTab({
    super.key,
    required this.order,
    required this.items,
    required this.failed,
    required this.onRetry,
  });

  final ControlOrder order;
  final List<ControlEstimate>? items;
  final bool failed;
  final VoidCallback onRetry;

  String _money(int amount) => '${groupAmount(amount)} ₸';

  @override
  Widget build(BuildContext context) => OrderV31Theme(builder: _tab);

  Widget _tab(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    if (failed && items == null) {
      return OrderTabBody31(
        child: ZV31State.error(
          key: const Key('estimates-failed'),
          title: s['dirFailed'],
          action: s['retry'],
          onAction: onRetry,
        ),
      );
    }
    final estimates = items;
    if (estimates == null) {
      return const OrderTabBody31(child: ZSkeleton(key: Key('estimates-loading'), height: 160));
    }
    ControlEstimate? latestOfKind(String kind) {
      ControlEstimate? found;
      for (final e in estimates) {
        if (e.kind == kind) found = e;
      }
      return found;
    }

    final base = latestOfKind('estimate');
    final extra = latestOfKind('extra');
    if (base == null && extra == null) {
      return OrderTabBody31(
        child: ZV31State.empty(key: const Key('estimates-empty'), title: s['odEstimateNone']),
      );
    }
    final materials = [
      for (final e in [?base, ?extra])
        for (final l in e.lines)
          if (l.kind == 'material') l,
    ];
    List<ControlEstimateLine> works(ControlEstimate e) => [
      for (final l in e.lines)
        if (l.kind != 'material') l,
    ];
    final head = estimates.reduce((a, b) => b.createdAt.isAfter(a.createdAt) ? b : a);
    final tone = switch (head.status) {
      'approved' => ZV31Tone.success,
      'rejected' => ZV31Tone.danger,
      _ => ZV31Tone.info,
    };
    final notes = [
      for (final e in [?base, ?extra])
        if ((e.note ?? '').trim().isNotEmpty) e.note!.trim(),
    ];
    Widget heading(String text) => Text(text, style: ZV31Text.bodyStrong.copyWith(color: z.ink));
    final sections = [
      Wrap(
        key: const Key('estimate-status-card'),
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 4,
        children: [
          heading(orderV31Text(context, 'estimate')),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              ZV31StatusTag('${s['odEstimateStatus']}: ${s['est_${head.status}']}', tone: tone),
              Text(orderTimestamp(s, head.decidedAt ?? head.createdAt), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
            ],
          ),
        ],
      ),
      if (base != null)
        _section(context, const Key('estimate-estimate'), orderV31Text(context, 'mainWorks'), works(base),
            fallback: base.lines.isEmpty ? (base.title, base.amountTenge) : null),
      if (extra != null)
        _section(context, const Key('estimate-extra'), s['odExtraWorks'], works(extra),
            fallback: extra.lines.isEmpty ? (extra.title, extra.amountTenge) : null),
      if (materials.isNotEmpty) _section(context, const Key('estimate-materials'), orderV31Text(context, 'materials'), materials),
      if (notes.isNotEmpty)
        OrderQuote31(
          key: const Key('estimate-note'),
          title: WireStrings.of(context)['estComment'],
          text: notes.join('\n'),
        ),
    ];
    final grand = (base?.amountTenge ?? 0) + (extra?.amountTenge ?? 0);
    final totals = OrderCard31(
      key: const Key('estimate-total-card'),
      children: [
        if (base != null) OrderLine31(s['odEstimateBase'], _money(base.amountTenge), shortValue: true),
        if (extra != null) OrderLine31(s['odEstimateExtra'], _money(extra.amountTenge), shortValue: true),
        OrderLine31(s['odEstimateMaterials'], _money(materials.fold(0, (a, l) => a + l.lineTotalTenge)), shortValue: true),
        OrderLine31(s['odEstimateGrand'], _money(grand), shortValue: true),
      ],
    );
    return OrderTabBody31(
      listKey: const Key('detail-estimate'),
      child: OrderColumns31(endWidth: 300, start: sections, end: [totals]),
    );
  }

  /// One block of lines: a table on a wide screen, two-line rows on a narrow one.
  Widget _section(
    BuildContext context,
    Key key,
    String title,
    List<ControlEstimateLine> lines, {
    (String, int)? fallback,
  }) {
    final w = WireStrings.of(context);
    final z = ZV31.of(context);
    final body = ZV31Text.body.copyWith(color: z.ink);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    Widget cell(String text, int flex, {TextStyle? style, TextAlign align = TextAlign.start}) =>
        Expanded(flex: flex, child: Text(text, textAlign: align, style: style ?? body));
    return Column(
      key: key,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Text(title, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
        OrderCard31(
          padding: EdgeInsets.zero,
          children: [
            LayoutBuilder(
              builder: (context, bounds) {
                final wide = bounds.maxWidth >= 520 && MediaQuery.textScalerOf(context).scale(16) <= 20;
                Widget padded(Widget child) => Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10), child: child);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (wide && lines.isNotEmpty)
                      Container(
                        color: z.surfaceAlt,
                        child: padded(
                          Row(
                            children: [
                              cell(w['estColWork'], 40, style: muted),
                              cell(w['estColQty'], 12, style: muted),
                              cell(w['estColUnit'], 12, style: muted),
                              cell(w['estColPrice'], 18, style: muted, align: TextAlign.right),
                              cell(w['estColSum'], 18, style: muted, align: TextAlign.right),
                            ],
                          ),
                        ),
                      ),
                    if (fallback != null)
                      padded(Row(children: [cell(fallback.$1, 70), cell(_money(fallback.$2), 30, align: TextAlign.right)])),
                    if (lines.isEmpty && fallback == null) padded(Text('—', style: muted)),
                    for (final (i, line) in lines.indexed) ...[
                      if (i > 0 || wide) Divider(height: 1, color: z.divider),
                      padded(
                        wide
                            ? Row(
                                children: [
                                  cell(line.title, 40),
                                  cell('${line.qty}', 12),
                                  cell(line.unit, 12),
                                  cell(_money(line.unitPriceTenge), 18, align: TextAlign.right),
                                  cell(_money(line.lineTotalTenge), 18, align: TextAlign.right),
                                ],
                              )
                            : Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(line.title, style: body),
                                        Text('${line.qty} ${line.unit} · ${_money(line.unitPriceTenge)}', style: muted),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(_money(line.lineTotalTenge), style: body),
                                ],
                              ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ],
        ),
      ],
    );
  }
}
