import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'biz_colors.dart';
import 'order_presentation.dart';
import 'order_surface.dart';
import 'strings.dart';

/// The event that closed a cancelled or declined order, or null when the timeline does not carry it.
OrderEvent? closingEvent(List<OrderEvent> events, OrderStatus status) {
  final actions = status == OrderStatus.cancelled ? const {'cancel'} : const {'decline', 'auto_decline'};
  for (final e in events.reversed) {
    if (e.toStatus == status.name) return e;
  }
  for (final e in events.reversed) {
    if (actions.contains(e.action)) return e;
  }
  return null;
}

/// Refs 30: reason, initiator and time of a cancelled (or declined) order as the first card.
/// Only server values are shown; a missing one says so. Free-text reasons never reach the partner.
class OrderCancellationCard extends StatelessWidget {
  const OrderCancellationCard({super.key, required this.order, required this.events, required this.loading});
  final Order order;
  final List<OrderEvent> events;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final cancelled = order.status == OrderStatus.cancelled;
    final event = closingEvent(events, order.status);
    final unknown = loading ? '…' : s['closedNoData'];
    final category = order.cancelReasonCategory;
    final reason = cancelled
        ? (category != null ? s['cancelCategory_$category'] : cancelledByLabel(s, order))
        : (event?.action == 'auto_decline' ? s['ntf_auto_decline'] : s['closedNoData']);
    final role = (cancelled ? order.cancelledBy : null) ?? event?.actorRole ?? '';
    final divider = Divider(height: 1, indent: 48, color: z.outline.withValues(alpha: 0.6));
    return OrderSurface(
      key: const Key('order-cancelled-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Fact(
            key: const Key('order-cancel-category'),
            icon: Icons.event_busy_outlined,
            color: z.danger,
            title: s[cancelled ? 'cancelCategoryTitle' : 'closedDeclineReason'],
            value: reason,
          ),
          divider,
          _Fact(
            key: const Key('order-cancelled-by'),
            icon: Icons.person_outline,
            color: BizColors.brand,
            title: s['cancelInitiator'],
            value: role.isEmpty ? unknown : actorLabel(s, role),
          ),
          divider,
          _Fact(
            key: const Key('order-cancelled-at'),
            icon: Icons.schedule_outlined,
            color: BizColors.brand,
            title: s[cancelled ? 'cancelAtLabel' : 'declineAtLabel'],
            value: event == null ? unknown : formatDayTime(s, event.at),
          ),
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({super.key, required this.icon, required this.color, required this.title, required this.value});
  final IconData icon;
  final Color color;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: ZSpace.sm),
      child: Row(
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                Text(value, style: t.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
