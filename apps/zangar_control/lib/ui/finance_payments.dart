import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_api.dart';
import 'strings.dart';


import 'finance_display.dart';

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
                      color: const Color(0xFF7939E4).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.payments_outlined, size: 21, color: Color(0xFF7939E4)),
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
                    child: Text(
                      financeMoney(p.amountTenge),
                      style: t.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: ZSpace.xs),
              Align(
                alignment: Alignment.centerRight,
                child: ZStatusBadge(kind: paymentStatusKind(p.status), label: paymentStatusLabel(s, p.status)),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _table(BuildContext context, Strings s, List<ControlPayment> items, {bool shrinkWrap = false}) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    Widget head(String text, int flex) => Expanded(
      flex: flex,
      child: Text(
        text,
        style: theme.textTheme.bodySmall?.copyWith(color: colors.muted, fontWeight: FontWeight.w600),
      ),
    );
    Widget cell(String text, int flex, {FontWeight? weight}) => Expanded(
      flex: flex,
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodyMedium?.copyWith(fontWeight: weight),
      ),
    );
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
              head(s['catThCreated'], 18),
              head(s['ordersThNumber'], 14),
              head(s['catThService'], 26),
              head(s['spThCompany'], 18),
              head(s['finThAmount'], 14),
              head(s['finThCommission'], 12),
              head(s['catThStatus'], 16),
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
                  cell(p.createdAt == null ? '—' : formatWhen(s.lang, p.createdAt!), 18),
                  cell(p.orderNumber.isEmpty ? '—' : p.orderNumber, 14, weight: FontWeight.w600),
                  cell(p.serviceTitle, 26),
                  cell(p.partnerName, 18),
                  cell(financeMoney(p.amountTenge), 14, weight: FontWeight.w600),
                  cell(financeMoney(p.commissionTenge), 12),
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
