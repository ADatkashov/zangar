import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';

import '../orders/models.dart';
import 'closed_order_body.dart' show isClosedWithoutWork;
import 'order_presentation.dart' show orderAddress;
import 'strings.dart';

/// «Открыть на карте» / «Построить маршрут» for the order's job site. Only the backend point goes to a navigator;
/// without one the address can just be copied. Cancelled and declined orders offer no route: nobody drives there.
class OrderMapActions extends StatelessWidget {
  const OrderMapActions({super.key, required this.order, this.padding = const EdgeInsets.only(top: ZSpace.sm)});

  final Order order;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final address = order.street.trim().isEmpty ? null : orderAddress(Strings.of(context), order);
    if (address == null && MapDestination.tryParse(order.latitude, order.longitude) == null) return const SizedBox.shrink();
    final buttons = MapActionButtons(
      latitude: order.latitude,
      longitude: order.longitude,
      address: address,
      showRoute: !isClosedWithoutWork(order),
    );
    return Padding(padding: padding, child: _compact(context, buttons));
  }

  /// Smaller labels than the app's full-width buttons, so both actions share one row on usual phone widths.
  Widget _compact(BuildContext context, Widget child) {
    final style = Theme.of(context).outlinedButtonTheme.style ?? const ButtonStyle();
    return OutlinedButtonTheme(
      data: OutlinedButtonThemeData(
        style: style.copyWith(
          padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: ZSpace.xs)),
          textStyle: WidgetStatePropertyAll(Theme.of(context).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600)),
        ),
      ),
      child: child,
    );
  }
}
