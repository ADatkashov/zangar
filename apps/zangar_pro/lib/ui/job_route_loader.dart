import 'package:http/http.dart' as http;
import 'package:kunde_maps_sdk/kunde_maps_sdk.dart';

/// A road route from the specialist to the customer point.
class RouteLeg {
  const RouteLeg({required this.origin, required this.route});
  final GeoPoint origin;
  final MapRoute route;

  int get meters => route.meters.round();
  int get minutes => Eta.fromSeconds(route.seconds).minutes;
}

/// Resolves the route from the device position to [destination]; null when the
/// position or the routing service is unavailable (the route UI is then hidden,
/// never faked).
typedef RouteLoader = Future<RouteLeg?> Function(
  GeoPoint destination,
  String language,
);

/// Default loader: device GPS + the KUNDE Maps routing API.
Future<RouteLeg?> loadRouteFromDevice(
  GeoPoint destination,
  String language,
) async {
  final client = http.Client();
  try {
    final origin = await const Geolocation().currentPoint();
    if (origin == null) return null;
    final routing = Routing(
      MapsClient(MapsConfig.fromEnvironment(language: language), client),
    );
    final preview = await routing.preview(origin, destination);
    return RouteLeg(origin: origin, route: preview.route);
  } catch (_) {
    return null;
  } finally {
    client.close();
  }
}

/// A missing route must not prevent opening the destination in another navigator.
Future<RouteLeg?> loadRouteSafely(RouteLoader loader, GeoPoint point, String language) async {
  try {
    return await loader(point, language).timeout(const Duration(seconds: 20));
  } on Object {
    return null;
  }
}
