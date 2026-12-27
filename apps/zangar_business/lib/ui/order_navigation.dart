import 'package:material_ui/material_ui.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'incoming_order_screen.dart';
import 'order_screen.dart';

Future<void> openBusinessOrder(
  BuildContext context, {
  required OrdersApi api,
  required Order order,
  required WidgetBuilder notificationsBuilder,
}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => order.canDecide
        ? IncomingOrderScreen(
            api: api,
            order: order,
            notificationsBuilder: notificationsBuilder,
          )
        : OrderScreen(api: api, order: order),
  ),
);
