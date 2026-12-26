import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_api.dart';
import 'amount_format.dart';
import 'strings.dart';

import 'finance_display.dart';
import 'control_palette.dart';

class FinancePayments extends StatelessWidget {
  const FinancePayments({super.key, required this.items, required this.onDetails});
  final List<ControlPayment> items;
  final ValueChanged<ControlPayment> onDetails;
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return LayoutBuilder(
      builder: (context, bounds) {
        final wide = bounds.maxWidth >= 700 && MediaQuery.textScalerOf(context).scale(16) <= 20;
        return wide ? _table(context, s, items, shrinkWrap: true) : _cards(context, s, items, shrinkWrap: true);
      },
    );
  }

  Widget _cards(BuildContext context, Strings s, List<ControlPayment> items, {bool shrinkWrap = false}) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return ListView.separated(
      key: const Key('fin-list'),
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: const EdgeInsets.all(ZSpace.md),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: ZSpace.md),
      itemBuilder: (context, i) {
        final p = items[i];
        return ZCard(
          key: Key('payment-${p.intentId}'),
          onTap: () => onDetails(p),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: controlViolet.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.payments_outlined, size: 21, color: controlViolet),
                  ),
                  const SizedBox(width: ZSpace.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          p.orderNumber.isNotEmpty ? '${p.orderNumber} · ${p.serviceTitle}' : p.serviceTitle,
                          style: t.titleSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          p.partnerName,
                          style: t.bodySmall?.copyWith(color: z.muted),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: ZSpace.sm),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        formatTenge(p.amountTenge),
                        style: t.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                        maxLines: 1,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: ZSpace.xs),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: ZSpace.sm,
                runSpacing: 4,
                children: [
                  if (p.createdAt != null)
                    Text(
                      formatWhen(s.lang, p.createdAt!.toLocal()),
                      key: Key('payment-date-${p.intentId}'),
                      style: t.bodySmall?.copyWith(color: z.muted),
                    ),
                  ZStatusBadge(kind: paymentStatusKind(p.status), label: paymentStatusLabel(s, p.status)),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _table(BuildContext context, Strings s, List<ControlPayment> items, {bool shrinkWrap = false}) {
    return ListView(
      key: const Key('fin-table'),
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm, vertical: ZSpace.sm),
          child: Row(
            children: [
              financeHeading(context, s['catThCreated'], 18),
              financeHeading(context, s['ordersThNumber'], 14),
              financeHeading(context, s['catThService'], 26),
              financeHeading(context, s['spThCompany'], 18),
              financeHeading(context, s['finThAmount'], 14),
              financeHeading(context, s['finThCommission'], 12),
              financeHeading(context, s['catThStatus'], 16),
            ],
          ),
        ),
        const Divider(height: 1),
        for (final p in items)
          InkWell(
            key: Key('payment-${p.intentId}'),
            onTap: () => onDetails(p),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm, vertical: 10),
              child: Row(
                children: [
                  financeCell(context, p.createdAt == null ? '—' : formatWhen(s.lang, p.createdAt!), 18),
                  financeCell(context, p.orderNumber.isEmpty ? '—' : p.orderNumber, 14, weight: FontWeight.w600),
                  financeCell(context, p.serviceTitle, 26),
                  financeCell(context, p.partnerName, 18),
                  financeCell(context, formatTenge(p.amountTenge), 14, weight: FontWeight.w600),
                  financeCell(context, formatTenge(p.commissionTenge), 12),
                  Expanded(
                    flex: 16,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: ZStatusBadge(kind: paymentStatusKind(p.status), label: paymentStatusLabel(s, p.status)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        const Divider(height: 1),
      ],
    );
  }
}
