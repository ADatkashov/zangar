import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_api.dart';
import '../orders/orders_page_api.dart';
import 'amount_format.dart';
import 'control_tabs.dart';
import 'localization/wire_strings.dart';
import 'order_info_card.dart';
import 'order_presentation.dart';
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
    this.extras,
  });

  final ControlOrder order;
  final List<ControlEstimate>? items;
  final bool failed;
  final VoidCallback onRetry;
  final OrderExtras? extras;

  String _money(int amount) => '${groupAmount(amount)} ₸';

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    if (failed && items == null) {
      return ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          ZStateView(
            key: const Key('estimates-failed'),
            icon: Icons.cloud_off_outlined,
            title: s['dirFailed'],
            actionLabel: s['retry'],
            onAction: onRetry,
          ),
        ],
      );
    }
    final estimates = items;
    if (estimates == null) {
      return ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: const [ZSkeleton(key: Key('estimates-loading'), height: 160)],
      );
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
      return ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [ZEmptyState(key: const Key('estimates-empty'), title: s['odEstimateNone'])],
      );
    }
    return ListView(
      key: const Key('detail-estimate'),
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        LayoutBuilder(
          builder: (context, bounds) {
            final wide = bounds.maxWidth >= 900 && MediaQuery.textScalerOf(context).scale(16) <= 20;
            final info = OrderInfoCard(order: order, extras: extras);
            final baseCard = base == null ? null : _baseCard(context, base);
            final extraCard = extra == null ? null : _extraCard(context, extra, wide);
            final note = _comment(context, [?base, ?extra]);
            final totals = _totals(context, base, extra);
            final status = _statusCard(context, estimates);
            const gap = SizedBox(height: ZSpace.md);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (wide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: info),
                      const SizedBox(width: ZSpace.md),
                      Expanded(child: baseCard ?? status),
                    ],
                  )
                else ...[info, if (baseCard != null) ...[gap, baseCard]],
                if (extraCard != null) ...[gap, extraCard],
                gap,
                if (wide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 3, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [if (note != null) ...[note, gap], if (baseCard != null) status])),
                      const SizedBox(width: ZSpace.md),
                      Expanded(flex: 2, child: totals),
                    ],
                  )
                else ...[totals, gap, if (note != null) ...[note, gap], status],
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _baseCard(BuildContext context, ControlEstimate base) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return ZCard(
      key: const Key('estimate-estimate'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(s['odWorks'], style: t.titleMedium)),
              Text(_money(base.amountTenge), style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            ],
          ),
          const Divider(height: 20),
          if (base.lines.isEmpty)
            Text(base.title, style: t.bodyMedium)
          else
            for (final line in base.lines)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(line.title, style: t.bodyMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
                          Text('${line.qty} ${line.unit} · ${_money(line.unitPriceTenge)}', style: t.bodySmall?.copyWith(color: z.muted)),
                        ],
                      ),
                    ),
                    Text(_money(line.lineTotalTenge), style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  Widget _extraCard(BuildContext context, ControlEstimate extra, bool wide) {
    final s = Strings.of(context);
    final w = WireStrings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    Widget cell(String text, int flex, {TextStyle? style, TextAlign align = TextAlign.start}) =>
        Expanded(flex: flex, child: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: align, style: style ?? t.bodyMedium));
    final head = t.bodySmall?.copyWith(color: z.muted, fontWeight: FontWeight.w600);
    return ZCard(
      key: const Key('estimate-extra'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s['odExtraWorks'], style: t.titleMedium),
          const SizedBox(height: ZSpace.sm),
          if (wide && extra.lines.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm, vertical: ZSpace.sm),
              decoration: BoxDecoration(color: controlViolet.withValues(alpha: 0.07), borderRadius: BorderRadius.circular(8)),
              child: Row(
                children: [
                  cell(w['estColWork'], 40, style: head),
                  cell(w['estColQty'], 12, style: head, align: TextAlign.center),
                  cell(w['estColUnit'], 12, style: head, align: TextAlign.center),
                  cell(w['estColPrice'], 18, style: head, align: TextAlign.right),
                  cell(w['estColSum'], 18, style: head, align: TextAlign.right),
                ],
              ),
            ),
          if (extra.lines.isEmpty) Text(extra.title, style: t.bodyMedium),
          for (final (i, line) in extra.lines.indexed) ...[
            if (i > 0) const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm, vertical: 10),
              child: wide
                  ? Row(
                      children: [
                        cell(line.title, 40),
                        cell('${line.qty}', 12, align: TextAlign.center),
                        cell(line.unit, 12, align: TextAlign.center),
                        cell(_money(line.unitPriceTenge), 18, align: TextAlign.right),
                        cell(_money(line.lineTotalTenge), 18, align: TextAlign.right, style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
                      ],
                    )
                  : Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(line.title, style: t.bodyMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
                              Text('${line.qty} ${line.unit} · ${_money(line.unitPriceTenge)}', style: t.bodySmall?.copyWith(color: z.muted)),
                            ],
                          ),
                        ),
                        Text(_money(line.lineTotalTenge), style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
                      ],
                    ),
            ),
          ],
        ],
      ),
    );
  }

  /// The specialist's own notes on the estimate; nothing is drawn without one.
  Widget? _comment(BuildContext context, List<ControlEstimate> shown) {
    final notes = [for (final e in shown) if ((e.note ?? '').trim().isNotEmpty) e.note!.trim()];
    if (notes.isEmpty) return null;
    final t = Theme.of(context).textTheme;
    return ZCard(
      key: const Key('estimate-note'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(WireStrings.of(context)['estComment'], style: t.titleSmall),
          const SizedBox(height: ZSpace.xs),
          for (final n in notes) Text(n, style: t.bodyMedium),
        ],
      ),
    );
  }

  Widget _totals(BuildContext context, ControlEstimate? base, ControlEstimate? extra) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final materials = [
      for (final e in [base, extra])
        if (e != null)
          for (final l in e.lines)
            if (l.kind == 'material') l.lineTotalTenge,
    ].fold<int>(0, (a, b) => a + b);
    final grand = (base?.amountTenge ?? 0) + (extra?.amountTenge ?? 0);
    return ZCard(
      key: const Key('estimate-total-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s['odEstimateTotal'], style: t.titleMedium),
          const SizedBox(height: ZSpace.sm),
          if (base != null) _totalRow(context, s['odEstimateBase'], _money(base.amountTenge)),
          if (extra != null) _totalRow(context, s['odEstimateExtra'], _money(extra.amountTenge)),
          _totalRow(context, s['odEstimateMaterials'], _money(materials)),
          const SizedBox(height: ZSpace.sm),
          Container(
            padding: const EdgeInsets.all(ZSpace.sm),
            decoration: BoxDecoration(color: controlViolet.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(10)),
            child: Row(
              children: [
                Expanded(child: Text(s['odEstimateGrand'], style: t.titleSmall)),
                Text(_money(grand), style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusCard(BuildContext context, List<ControlEstimate> estimates) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final head = estimates.reduce((a, b) => b.createdAt.isAfter(a.createdAt) ? b : a);
    return ZCard(
      key: const Key('estimate-status-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s['odEstimateStatus'], style: t.titleMedium),
          const SizedBox(height: ZSpace.sm),
          ZStatusBadge(
            kind: head.status == 'approved'
                ? ZStatusKind.success
                : head.status == 'rejected'
                ? ZStatusKind.declined
                : ZStatusKind.pending,
            label: s['est_${head.status}'],
          ),
          const SizedBox(height: ZSpace.xs),
          Text(orderTimestamp(s, head.decidedAt ?? head.createdAt), style: t.bodySmall?.copyWith(color: z.muted)),
        ],
      ),
    );
  }

  Widget _totalRow(BuildContext context, String label, String value) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Expanded(child: Text(label, style: t.bodyMedium?.copyWith(color: z.muted))),
          Text(value, style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
