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

/// BZ-V3-058: reason, initiator and time of a cancelled (or declined) order as the grey block.
/// Only server values are shown; a missing one says so. Free-text reasons never reach the partner.
class OrderCancellationCard extends StatelessWidget {
  const OrderCancellationCard({super.key, required this.order, required this.events, required this.loading});
  final Order order;
  final List<OrderEvent> events;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final cancelled = order.status == OrderStatus.cancelled;
    final event = closingEvent(events, order.status);
    final unknown = loading ? '…' : s['closedNoData'];
    final category = order.cancelReasonCategory;
    final reason = cancelled
        ? (category != null ? s['cancelCategory_$category'] : cancelledByLabel(s, order))
        : (event?.action == 'auto_decline' ? s['ntf_auto_decline'] : s['closedNoData']);
    final role = (cancelled ? order.cancelledBy : null) ?? event?.actorRole ?? '';
    return OrderTextBlock(
      key: const Key('order-cancelled-card'),
      children: [
        _Fact(key: const Key('order-cancel-category'), title: s[cancelled ? 'cancelCategoryTitle' : 'closedDeclineReason'], value: reason),
        _Fact(key: const Key('order-cancelled-by'), title: s['cancelInitiator'], value: role.isEmpty ? unknown : actorLabel(s, role)),
        _Fact(key: const Key('order-cancelled-at'), title: s[cancelled ? 'cancelAtLabel' : 'declineAtLabel'], value: event == null ? unknown : formatDayTime(s, event.at)),
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({super.key, required this.title, required this.value});
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
        Text(value, style: ZV31Text.body.copyWith(color: z.ink)),
      ]),
    );
  }
}
