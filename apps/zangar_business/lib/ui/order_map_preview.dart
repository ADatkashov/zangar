import 'package:kunde_maps_sdk/kunde_maps_sdk.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'order_map_actions.dart';
import 'strings.dart';

/// Builds the order-location map. Injectable so widget tests substitute a harmless
/// container for the platform map view (the Client `AddressMapBuilder` pattern, ADR-010).
typedef OrderMapBuilder = Widget Function(BuildContext context, double latitude, double longitude);

/// The embedded map of an order that has a stored point, with the maps actions under it: finished and closed orders.
/// The order under way opens the point from its address row (BZ-V3-035).
class OrderMapPreview extends StatelessWidget {
  const OrderMapPreview({super.key, required this.order, this.builder});
  final Order order;
  final OrderMapBuilder? builder;

  @override
  Widget build(BuildContext context) {
    if (order.latitude == null || order.longitude == null) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 8),
      ClipRRect(
        borderRadius: BorderRadius.circular(ZV31.of(context).radiusThumb),
        child: SizedBox(key: const Key('order-map'), height: 200, child: (builder ?? _kundeOrderMap)(context, order.latitude!, order.longitude!)),
      ),
      OrderMapActions(order: order),
    ]);
  }
}

/// The real map: the owner's KUNDE Maps SDK over the self-hosted PMTiles stack
/// (ADR-010). `fromEnvironment` supplies the DEV platform URLs by default; builds
/// for other environments pass the same dart-defines the KUNDE app uses. No API
/// key belongs in a mobile build.
Widget _kundeOrderMap(BuildContext context, double latitude, double longitude) {
  final point = GeoPoint(latitude, longitude);
  final dark = Theme.of(context).brightness == Brightness.dark;
  return KundeMapView(
    config: MapsConfig.fromEnvironment(language: Strings.of(context).lang),
    initialCenter: point,
    initialZoom: 15,
    dark: dark,
    onReady: (controller) => controller.markers.setAll([MapMarker(id: 'order', point: point, color: MapMarker.destination)]),
  );
}
