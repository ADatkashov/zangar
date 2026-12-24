import '../orders/models.dart';

/// Tabs of the order list (ref 16).
enum OrderFilter { all, newOrders, inWork, waiting, completed, cancelled }

/// Accepted by the company but not yet taken by a specialist.
const _waitingStatuses = {OrderStatus.confirmed, OrderStatus.assigned};

bool matchesOrderFilter(Order order, OrderFilter filter) => switch (filter) {
  OrderFilter.all => true,
  OrderFilter.newOrders => order.status == OrderStatus.pending,
  OrderFilter.inWork => order.isOpen && !_waitingStatuses.contains(order.status) && order.status != OrderStatus.pending,
  OrderFilter.waiting => _waitingStatuses.contains(order.status),
  OrderFilter.completed => order.status == OrderStatus.completed,
  OrderFilter.cancelled => order.status == OrderStatus.cancelled || order.status == OrderStatus.declined,
};
