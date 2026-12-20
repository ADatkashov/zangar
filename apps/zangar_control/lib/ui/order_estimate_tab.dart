import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_api.dart';
import 'amount_format.dart';
import 'order_presentation.dart';
import 'strings.dart';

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
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final o = order;
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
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
        children: [
          ZEmptyState(
            key: const Key('estimates-empty'),
            title: s['odEstimateNone'],
          ),
        ],
      );
    }
    final materials = [
      for (final e in [base, extra])
        if (e != null) ...[
          for (final l in e.lines)
            if (l.kind == 'material') l.lineTotalTenge,
        ],
    ].fold<int>(0, (a, b) => a + b);
    final grand = (base?.amountTenge ?? 0) + (extra?.amountTenge ?? 0);
    final latest = [...estimates]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final head = latest.isEmpty ? null : latest.first;

    Widget linesCard(String title, ControlEstimate e, bool withChecks) {
      return ZCard(
        key: Key('estimate-${e.kind}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: t.titleMedium),
            const SizedBox(height: ZSpace.sm),
            if (e.lines.isEmpty)
              Text(e.title, style: t.bodyMedium)
            else
              for (var i = 0; i < e.lines.length; i++) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    children: [
                      if (withChecks)
                        Icon(
                          e.status == 'approved'
                              ? Icons.check_box
                              : Icons.check_box_outline_blank,
                          size: 19,
                          color: e.status == 'approved'
                              ? const Color(0xFF7939E4)
                              : z.muted,
                        )
                      else
                        SizedBox(
                          width: 30,
                          child: Text(
                            '${i + 1}',
                            style: t.bodySmall?.copyWith(color: z.muted),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      const SizedBox(width: ZSpace.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              e.lines[i].title,
                              style: t.bodyMedium,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              '${e.lines[i].qty} ${e.lines[i].unit} · ${_money(e.lines[i].unitPriceTenge)}',
                              style: t.bodySmall?.copyWith(color: z.muted),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        _money(e.lines[i].lineTotalTenge),
                        style: t.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                if (i < e.lines.length - 1) const Divider(height: 1),
              ],
          ],
        ),
      );
    }

    final summary = ZCard(
      key: const Key('estimate-summary'),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: const Color(0xFF7939E4).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.build_outlined,
              color: Color(0xFF7939E4),
              size: 26,
            ),
          ),
          const SizedBox(width: ZSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  o.serviceTitle,
                  style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  o.orderNumber.isEmpty
                      ? o.partnerName
                      : '${o.orderNumber} · ${o.partnerName}',
                  style: t.bodySmall?.copyWith(color: z.muted),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '${orderVisitTime(s, o)} · ${o.address}',
                  style: t.bodySmall?.copyWith(color: z.muted),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
    final totalCard = ZCard(
      key: const Key('estimate-total-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s['odEstimateTotal'], style: t.titleMedium),
          const SizedBox(height: ZSpace.sm),
          if (base != null)
            _totalRow(context, s['odEstimateBase'], _money(base.amountTenge)),
          if (extra != null)
            _totalRow(context, s['odEstimateExtra'], _money(extra.amountTenge)),
          _totalRow(context, s['odEstimateMaterials'], _money(materials)),
          const SizedBox(height: ZSpace.sm),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: ZSpace.sm,
              vertical: ZSpace.sm,
            ),
            decoration: BoxDecoration(
              color: const Color(0xFF7939E4).withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(s['odEstimateGrand'], style: t.titleSmall),
                ),
                Text(
                  _money(grand),
                  style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    final statusCard = ZCard(
      key: const Key('estimate-status-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s['odEstimateStatus'], style: t.titleMedium),
          const SizedBox(height: ZSpace.sm),
          if (head != null) ...[
            ZStatusBadge(
              kind: head.status == 'approved'
                  ? ZStatusKind.success
                  : head.status == 'rejected'
                  ? ZStatusKind.declined
                  : ZStatusKind.pending,
              label: s['est_${head.status}'],
            ),
            const SizedBox(height: ZSpace.xs),
            Text(
              orderTimestamp(s, head.decidedAt ?? head.createdAt),
              style: t.bodySmall?.copyWith(color: z.muted),
            ),
          ],
        ],
      ),
    );
    return ListView(
      key: const Key('detail-estimate'),
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        LayoutBuilder(
          builder: (context, bounds) {
            if (bounds.maxWidth < 900) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  summary,
                  const SizedBox(height: ZSpace.md),
                  if (base != null) linesCard(s['odWorks'], base, false),
                  if (base != null && extra != null)
                    const SizedBox(height: ZSpace.md),
                  if (extra != null) linesCard(s['odExtraWorks'], extra, true),
                  const SizedBox(height: ZSpace.md),
                  totalCard,
                  const SizedBox(height: ZSpace.md),
                  statusCard,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 7,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      summary,
                      const SizedBox(height: ZSpace.md),
                      if (base != null) linesCard(s['odWorks'], base, false),
                      if (base != null && extra != null)
                        const SizedBox(height: ZSpace.md),
                      if (extra != null)
                        linesCard(s['odExtraWorks'], extra, true),
                    ],
                  ),
                ),
                const SizedBox(width: ZSpace.md),
                SizedBox(
                  width: 320,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      totalCard,
                      const SizedBox(height: ZSpace.md),
                      statusCard,
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _totalRow(BuildContext context, String label, String value) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: t.bodyMedium?.copyWith(color: z.muted)),
          ),
          Text(
            value,
            style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
