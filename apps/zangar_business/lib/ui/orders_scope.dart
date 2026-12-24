import 'package:material_ui/material_ui.dart';

import '../orders/orders_api.dart';

/// Makes the partner orders API available to screens reached outside the orders tab
/// (service statistics). Absent in previews and tests that do not provide it.
class OrdersScope extends InheritedWidget {
  const OrdersScope({super.key, required this.api, required super.child});
  final OrdersApi api;

  static OrdersApi? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<OrdersScope>()?.api;

  @override
  bool updateShouldNotify(OrdersScope old) => old.api != api;
}
