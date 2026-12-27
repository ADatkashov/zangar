import 'package:kunde_maps_sdk/kunde_maps_sdk.dart';
import 'package:material_ui/material_ui.dart';

import '../orders/orders_api.dart';
import 'strings.dart';

/// The order point on the owner's KUNDE Maps stack (kunde_maps_sdk over self-hosted PMTiles, ADR-010), the
/// same map Business and Pro show. Shown only when the order carries a customer point; the address text
/// above stays the fallback. No API key belongs in a mobile build (public quotas of the Maps platform).
class ControlOrderMap extends StatelessWidget {
  const ControlOrderMap({super.key, required this.order});

  final ControlOrder order;

  @override
  Widget build(BuildContext context) {
    final point = GeoPoint(order.latitude!, order.longitude!);
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        key: const Key('order-map'),
        height: 220,
        child: KundeMapView(
          config: MapsConfig.fromEnvironment(
            language: Strings.of(context).lang,
          ),
          initialCenter: point,
          initialZoom: 15,
          dark: Theme.of(context).brightness == Brightness.dark,
          onReady: (controller) => controller.markers.setAll([
            MapMarker(id: 'order', point: point, color: MapMarker.destination),
          ]),
        ),
      ),
    );
  }
}
