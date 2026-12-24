import 'package:material_ui/material_ui.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';

/// Lets the order screen open a specialist profile without importing it: the profile itself links back to orders.
class EmployeeProfileScope extends InheritedWidget {
  const EmployeeProfileScope({super.key, required this.open, required super.child});
  final void Function(BuildContext context, OrdersApi api, Specialist specialist) open;

  static EmployeeProfileScope? of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<EmployeeProfileScope>();

  @override
  bool updateShouldNotify(EmployeeProfileScope oldWidget) => false;
}
