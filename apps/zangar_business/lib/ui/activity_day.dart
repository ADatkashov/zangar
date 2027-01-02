import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'order_presentation.dart' show statusLabel;
import 'strings.dart';

String activityClock(int minutes) => '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

/// One booking of the busy calendar (BZ-V3-081): `V3/TimelineItem` with the service and time.
class ActivityOrderRow extends StatelessWidget {
  const ActivityOrderRow({super.key, required this.order, required this.onTap});
  final Order order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final from = order.slot.hour * 60 + order.slot.minute;
    final duration = order.slotMinutes;
    final time = duration == null ? activityClock(from) : '${activityClock(from)}–${activityClock(from + duration)}';
    // Narrow or large text: the time moves under the title.
    final roomy = MediaQuery.sizeOf(context).width / MediaQuery.textScalerOf(context).scale(1) >= 340;
    final item = ZV31TimelineItem(
      title: order.serviceTitle,
      state: switch (order.status) {
        OrderStatus.completed => ZV31StepState.done,
        OrderStatus.inProgress => ZV31StepState.current,
        _ => ZV31StepState.next,
      },
      stateLabel: statusLabel(s, order.status),
      time: roomy ? time : null,
    );
    return InkWell(
      key: Key('activity-order-${order.id}'),
      onTap: onTap,
      child: Padding(
        // 48 px touch target around the 40 px item.
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: roomy
            ? item
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  item,
                  Padding(
                    padding: const EdgeInsets.only(left: 36),
                    child: Text(time, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                  ),
                ],
              ),
      ),
    );
  }
}

/// The selected day: its bookings in time order.
class ActivityDay extends StatelessWidget {
  const ActivityDay({super.key, required this.orders, required this.onOpen});
  final List<Order> orders;
  final ValueChanged<Order> onOpen;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return Column(
      key: const Key('activity-timeline'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: [
        if (orders.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(s['employeeActivityEmptyDay'], key: const Key('activity-empty-day'), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
          ),
        for (final order in orders) ActivityOrderRow(order: order, onTap: () => onOpen(order)),
      ],
    );
  }
}
