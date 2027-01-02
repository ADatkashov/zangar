import 'package:material_ui/material_ui.dart';

import '../orders/orders_api.dart';
import '../partners/partners_api.dart';

/// Opens the company and the specialist of an order. The app supplies the screens: the order card cannot import them,
/// because both lead back to it through their order history.
class OrderPartyLinks extends InheritedWidget {
  const OrderPartyLinks({super.key, required this.company, required this.specialist, required super.child});

  final void Function(BuildContext context, Partner company, PartnersApi partners) company;
  final void Function(BuildContext context, PartnersApi partners, ControlOrdersApi? orders, GlobalSpecialist specialist) specialist;

  static OrderPartyLinks? maybeOf(BuildContext context) => context.getInheritedWidgetOfExactType<OrderPartyLinks>();

  @override
  bool updateShouldNotify(OrderPartyLinks old) => false;
}
