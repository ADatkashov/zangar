import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'biz_chrome.dart' show serviceGlyph;
import 'order_presentation.dart';
import 'strings.dart';

/// The Design V2 order card head: service tile, number, title, client and time, price and master.
/// Only what the order carries is shown.
class OrderSummaryRows extends StatelessWidget {
  const OrderSummaryRows({super.key, required this.order});
  final Order order;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final price = priceText(s, order);
    final when = [?order.customerName, formatDayTime(s, order.slot)].join(' · ');
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(color: z.primaryContainer, borderRadius: BorderRadius.circular(13)),
        child: Icon(serviceGlyph(order.serviceTitle), color: z.primary, size: 22),
      ),
      const SizedBox(width: ZSpace.sm),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              flex: 2,
              child: Text(order.orderNumber.isEmpty ? '' : '№${order.orderNumber}', style: t.bodySmall?.copyWith(color: z.muted)),
            ),
            Flexible(
              flex: 3,
              child: Wrap(alignment: WrapAlignment.end, spacing: ZSpace.xs, runSpacing: ZSpace.xs, children: [
                if (order.urgent) ZStatusBadge(kind: ZStatusKind.danger, label: s['urgentOrder']),
                ZStatusBadge(kind: kindOf(order.status), label: statusLabel(s, order.status)),
              ]),
            ),
          ]),
          Text(order.serviceTitle, style: t.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
          Text(when, style: t.bodySmall?.copyWith(color: z.muted)),
          const SizedBox(height: ZSpace.xs),
          Wrap(alignment: WrapAlignment.spaceBetween, spacing: ZSpace.sm, children: [
            if (price != null) Text(price, style: t.titleSmall?.copyWith(color: z.primary, fontWeight: FontWeight.w800)),
            Text(order.specialistName ?? s['v2NoMaster'], style: t.bodySmall?.copyWith(color: z.muted)),
          ]),
        ]),
      ),
    ]);
  }
}

/// A bordered Design V2 card that opens an order.
class OrderTile extends StatelessWidget {
  const OrderTile({super.key, required this.order, required this.onTap});
  final Order order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.sm),
      child: Material(
        color: z.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17), side: BorderSide(color: z.outline)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: const EdgeInsets.all(ZSpace.sm + 2), child: OrderSummaryRows(order: order)),
        ),
      ),
    );
  }
}
