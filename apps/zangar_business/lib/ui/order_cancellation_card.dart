import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'order_presentation.dart';
import 'strings.dart';
import 'order_surface.dart';

class OrderCancellationCard extends StatelessWidget {
  const OrderCancellationCard({super.key, required this.order, required this.cancelledAt});
  final Order order;
  final DateTime? cancelledAt;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final category = order.cancelReasonCategory;
    final reason = category != null ? s['cancelCategory_$category'] : cancelledByLabel(s, order);
    Widget row(Key key, IconData icon, Color iconColor, String title, String value) => Padding(
      key: key,
      padding: const EdgeInsets.symmetric(vertical: ZSpace.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: iconColor == const Color(0xFFE5484D)
                  ? const Color(0xFFFDECEC)
                  : (dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF)),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(width: ZSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                Text(value, style: t.bodyMedium?.copyWith(color: z.muted)),
              ],
            ),
          ),
        ],
      ),
    );
    return OrderSurface(
      key: const Key('order-cancelled-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          row(
            const Key('order-cancel-category'),
            Icons.event_busy_outlined,
            const Color(0xFFE5484D),
            s['cancelCategoryTitle'],
            reason,
          ),
          Divider(height: 1, color: z.outline.withValues(alpha: 0.6)),
          row(
            const Key('order-cancelled-by'),
            Icons.person_outline,
            const Color(0xFF7025EF),
            s['cancelInitiator'],
            actorLabel(s, order.cancelledBy ?? ''),
          ),
          if (cancelledAt != null) ...[
            Divider(height: 1, color: z.outline.withValues(alpha: 0.6)),
            row(
              const Key('order-cancelled-at'),
              Icons.schedule_outlined,
              const Color(0xFF7025EF),
              s['cancelAtLabel'],
              formatDayTime(s, cancelledAt!),
            ),
          ],
        ],
      ),
    );
  }
}
