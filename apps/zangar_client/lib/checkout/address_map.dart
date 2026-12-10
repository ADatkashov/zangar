import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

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

/// OpenStreetMap tiles through flutter_map. The public tile server is for development and light use; production needs a ZANGAR tile
/// provider (recorded as a gap in NEXT_TASK.md).
Widget osmAddressMap(
  BuildContext context, {
  required AddressMapController controller,
  required double initialLat,
  required double initialLon,
  required double initialZoom,
  required void Function(double lat, double lon, bool byUser) onCenter,
  required bool dark,
}) =>
    _OsmMap(controller: controller, lat: initialLat, lon: initialLon, zoom: initialZoom, onCenter: onCenter, dark: dark);

class _OsmMap extends StatefulWidget {
  const _OsmMap({required this.controller, required this.lat, required this.lon, required this.zoom, required this.onCenter, required this.dark});
  final AddressMapController controller;
  final double lat, lon, zoom;
  final void Function(double, double, bool) onCenter;
  final bool dark;

  @override
  State<_OsmMap> createState() => _OsmMapState();
}

class _OsmMapState extends State<_OsmMap> {
  final _map = MapController();
  int _seen = 0;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_move);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_move);
    _map.dispose();
    super.dispose();
  }

  void _move() {
    final c = widget.controller;
    if (c.stamp == _seen || c.targetLat == null) return;
    _seen = c.stamp;
    _map.move(LatLng(c.targetLat!, c.targetLon!), c.targetZoom);
  }

  static const _invert = ColorFilter.matrix(<double>[
    -0.8, 0, 0, 0, 255, //
    0, -0.8, 0, 0, 255,
    0, 0, -0.8, 0, 255,
    0, 0, 0, 1, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    final layer = TileLayer(
      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
      userAgentPackageName: 'kz.zangar.client',
      maxNativeZoom: 19,
    );
    return FlutterMap(
      mapController: _map,
      options: MapOptions(
        initialCenter: LatLng(widget.lat, widget.lon),
        initialZoom: widget.zoom,
        minZoom: 9,
        maxZoom: 19,
        interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
        onPositionChanged: (camera, hasGesture) => widget.onCenter(camera.center.latitude, camera.center.longitude, hasGesture),
      ),
      children: [
        widget.dark ? ColorFiltered(colorFilter: _invert, child: layer) : layer,
        SimpleAttributionLayer.singleLink(text: '© OpenStreetMap'),
      ],
    );
  }
}
