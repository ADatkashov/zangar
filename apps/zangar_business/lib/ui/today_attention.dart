import '../orders/models.dart';
import 'strings.dart';

/// One row per order that needs a decision, earliest booking first; an urgent flag is a second reason for an order
/// that is already waiting or unassigned.
List<({Order order, String reason})> todayAttention(Strings s, List<Order> today, DateTime now) {
  final rows = <({Order order, String reason})>[];
  String waited(Order o) {
    final deadline = o.decisionDeadline;
    if (deadline == null) return '';
    final minutes = now
        .difference(deadline.subtract(const Duration(minutes: 30)))
        .inMinutes;
    return minutes < 1
        ? ''
        : ' · ${s['todayWaitedMinutes'].replaceAll('{n}', '$minutes')}';
  }

  for (final order in today) {
    if (order.status == OrderStatus.pending) {
      final base = '${s['attentionPending']}${waited(order)}';
      rows.add((
        order: order,
        reason: order.urgent ? '$base · ${s['urgentOrder']}' : base,
      ));
    } else if (order.status == OrderStatus.confirmed &&
        order.specialistId == null) {
      rows.add((
        order: order,
        reason: order.urgent
            ? '${s['attentionNoSpecialist']} · ${s['urgentOrder']}'
            : s['attentionNoSpecialist'],
      ));
    }
  }
  rows.sort((a, b) => a.order.slot.compareTo(b.order.slot));
  return rows;
}
