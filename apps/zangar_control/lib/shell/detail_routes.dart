import 'package:material_ui/material_ui.dart';

import '../orders/orders_api.dart';
import '../ui/order_detail_screen.dart';
import 'control_destination.dart';
import 'destination_router.dart';

/// Order detail route named like a deep link / push destination, so the same order is not stacked twice.
Route<void> orderDetailRoute(ControlOrder order, ControlOrdersApi api) => MaterialPageRoute<void>(
  settings: RouteSettings(name: DestinationRouter.keyOf(ControlDestination(ControlDestinationKind.order, order.id))),
  builder: (_) => OrderDetailScreen(order: order, api: api),
);
