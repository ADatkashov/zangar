import 'package:flutter/widgets.dart';

import 'orders_api.dart';
import 'orders_controller.dart';

/// The orders backend and the list state shared by the shell tab and every order screen.
class OrdersScope extends InheritedWidget {
  const OrdersScope({super.key, required this.api, required this.controller, this.detailPoll = OrderDetailController.defaultPollInterval, required super.child});

  final OrdersApi api;
  final OrdersController controller;

  /// How often an open history screen refreshes the order (tests pass [Duration.zero]).
  final Duration detailPoll;

  static OrdersScope of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<OrdersScope>()!;

  @override
  bool updateShouldNotify(OrdersScope old) => api != old.api || controller != old.controller;
}
