import 'package:kunde_maps_sdk/kunde_maps_sdk.dart';
import 'package:material_ui/material_ui.dart';

import '../ui/strings.dart';

/// Moves the map from outside (search result, my location, saved address).
class AddressMapController extends ChangeNotifier {
  double? _lat, _lon;
  double _zoom = 16;
  int _stamp = 0;

  double? get targetLat => _lat;
  double? get targetLon => _lon;
  double get targetZoom => _zoom;
  int get stamp => _stamp;

  void moveTo(double lat, double lon, {double zoom = 17}) {
    _lat = lat;
    _lon = lon;
    _zoom = zoom;
    _stamp++;
    notifyListeners();
  }
}

/// Builds the interactive map. The pin stays in the centre of the widget: the user pans the map under it and [onCenter] reports the point
/// (`byUser` is true for a finger gesture, false when the map moved by itself).
typedef AddressMapBuilder = Widget Function(
  BuildContext context, {
  required AddressMapController controller,
  required double initialLat,
  required double initialLon,
  required double initialZoom,
  required void Function(double lat, double lon, bool byUser) onCenter,
  required bool dark,
});

/// The checkout map on the KUNDE Maps SDK (MapLibre over self-hosted PMTiles, ADR-010): no public raster tile server,
/// attribution drawn by the SDK, labels in the app language. URLs come from the SDK's `KUNDE_*_URL` dart-defines
/// (DEV platform by default); address search/reverse stays on the Home Services geo seam (city-box limited).
Widget kundeAddressMap(
  BuildContext context, {
  required AddressMapController controller,
  required double initialLat,
  required double initialLon,
  required double initialZoom,
  required void Function(double lat, double lon, bool byUser) onCenter,
  required bool dark,
}) =>
    _KundeMap(controller: controller, lat: initialLat, lon: initialLon, zoom: initialZoom, onCenter: onCenter, dark: dark);

class _KundeMap extends StatefulWidget {
  const _KundeMap({required this.controller, required this.lat, required this.lon, required this.zoom, required this.onCenter, required this.dark});
  final AddressMapController controller;
  final double lat, lon, zoom;
  final void Function(double, double, bool) onCenter;
  final bool dark;

  @override
  State<_KundeMap> createState() => _KundeMapState();
}

class _KundeMapState extends State<_KundeMap> {
  KundeMapController? _map;
  int _appliedStamp = 0;
  bool _byUserGesture = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_move);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_move);
    super.dispose();
  }

  void _move() {
    final c = widget.controller;
    if (c.stamp == _appliedStamp || c.targetLat == null) return;
    _appliedStamp = c.stamp;
    // Not ready yet (style still loading): onReady re-applies the latest target.
    _map?.camera.moveTo(GeoPoint(c.targetLat!, c.targetLon!), zoom: c.targetZoom);
  }

  void _ready(KundeMapController controller) {
    _map = controller;
    final c = widget.controller;
    if (_appliedStamp > 0 && c.targetLat != null) {
      controller.camera.moveTo(GeoPoint(c.targetLat!, c.targetLon!), zoom: c.targetZoom);
    }
  }

  @override
  Widget build(BuildContext context) {
    return KundeMapView(
      config: MapsConfig.fromEnvironment(language: Strings.of(context).sdkLocale),
      initialCenter: GeoPoint(widget.lat, widget.lon),
      initialZoom: widget.zoom,
      dark: widget.dark,
      onReady: _ready,
      onGestureStart: () => _byUserGesture = true,
      onCenterChanged: (center) {
        final byUser = _byUserGesture;
        _byUserGesture = false;
        widget.onCenter(center.lat, center.lon, byUser);
      },
    );
  }
}
