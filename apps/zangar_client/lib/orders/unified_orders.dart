import 'package:material_ui/material_ui.dart';
import '../verticals/vertical_module.dart';
import 'orders_models.dart';

/// The visits of the directions that pass the [filter] (null: all).
List<VerticalOrder> verticalOrders(BuildContext context, VerticalRegistry registry, OrdersTab tab, String? filter) => [
      for (final m in registry.modules)
        if (filter == null || filter == m.code) ...m.orders(context, tab),
    ];

bool verticalLoading(VerticalRegistry registry, String? filter) => registry.modules.any((m) => m.code == filter && m.ordersLoading);

bool verticalFailed(VerticalRegistry registry, String? filter) =>
    registry.modules.any((m) => (filter == null || filter == m.code) && m.ordersFailed);

/// «Show more» for the directions under [filter] that hold older visits.
List<Widget> verticalMore(VerticalRegistry registry, String? filter, String label) => [
      for (final m in registry.modules)
        if ((filter == null || filter == m.code) && m.hasMoreOrders)
          Center(child: TextButton(key: Key('orders-more-${m.code}'), onPressed: m.loadMoreOrders, child: Text(label))),
    ];

/// Home services alone keep the server's order; mixed lists are ordered by visit time (soonest first while
/// active, latest first in history).
List<Widget> mergeOrders(OrdersTab tab, List<VerticalOrder> home, List<VerticalOrder> other) {
  final all = [...home, ...other];
  if (other.isNotEmpty) all.sort((a, b) => tab == OrdersTab.active ? a.at.compareTo(b.at) : b.at.compareTo(a.at));
  return [for (final o in all) o.card];
}
