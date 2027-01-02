import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'order_presentation.dart';
import 'order_v31.dart';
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

/// BZ-V3-058: why a cancelled (or declined) order closed, as the grey block.
/// Only server values are shown; a missing one says so. Free-text reasons never reach the partner.
class OrderCancellationCard extends StatelessWidget {
  const OrderCancellationCard({super.key, required this.order, required this.events, required this.loading});
  final Order order;
  final List<OrderEvent> events;
  final bool loading;

  String _reason(Strings s) {
    if (order.status == OrderStatus.cancelled) {
      final by = cancelledByLabel(s, order);
      final category = order.cancelReasonCategory;
      return category == null ? by : '$by: ${s['cancelCategory_$category']}';
    }
    if (closingEvent(events, order.status)?.action == 'auto_decline') return s['ntf_auto_decline'];
    return loading ? '…' : s['closedNoData'];
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return OrderTextBlock(
      key: const Key('order-cancelled-card'),
      label: s[order.status == OrderStatus.cancelled ? 'closedReason' : 'closedDeclineReason'],
      children: [Text(_reason(s), key: const Key('order-cancel-category'), style: ZV31Text.body.copyWith(color: z.ink))],
    );
  }
}
