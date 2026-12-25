import 'package:flutter/foundation.dart';

import 'destination.dart';

/// Show the point, or build a route to it from the phone's current position (the navigator resolves that itself).
enum MapAction { show, route }

/// The supported navigators. Links are the providers' public URL schemes and web URLs.
enum NavApp {
  dgis('2GIS'),
  googleMaps('Google Maps'),
  yandexMaps('Яндекс Карты'),
  yandexNavigator('Яндекс Навигатор'),
  appleMaps('Apple Maps');

  const NavApp(this.title);

  /// Brand name, not localised.
  final String title;

  static NavApp? byName(String? name) {
    for (final app in values) {
      if (app.name == name) return app;
    }
    return null;
  }

  bool supports(TargetPlatform platform) =>
      platform == TargetPlatform.iOS || (platform == TargetPlatform.android && this != appleMaps);

  /// Cheap URL used only to ask the OS whether the app is installed (see AndroidManifest `<queries>` and
  /// `LSApplicationQueriesSchemes`).
  Uri probe(TargetPlatform platform) => Uri.parse(switch (this) {
        dgis => 'dgis://2gis.ru',
        googleMaps => platform == TargetPlatform.iOS ? 'comgooglemaps://' : 'google.navigation:q=0,0',
        yandexMaps => 'yandexmaps://',
        yandexNavigator => 'yandexnavi://',
        appleMaps => 'maps://',
      });

  /// Link into the installed app.
  Uri appUri(MapAction action, MapDestination to, TargetPlatform platform) {
    final lat = _n(to.latitude), lon = _n(to.longitude);
    final route = action == MapAction.route;
    return Uri.parse(switch (this) {
      dgis => route ? 'dgis://2gis.ru/routeSearch/rsType/car/to/$lon,$lat' : 'dgis://2gis.ru/geo/$lon,$lat',
      googleMaps => platform == TargetPlatform.iOS
          ? (route ? 'comgooglemaps://?daddr=$lat,$lon&directionsmode=driving' : 'comgooglemaps://?q=$lat,$lon')
          : webUri(action, to).toString(),
      yandexMaps =>
        route ? 'yandexmaps://maps.yandex.ru/?rtext=~$lat,$lon&rtt=auto' : 'yandexmaps://maps.yandex.ru/?pt=$lon,$lat&z=$_zoom&l=map',
      yandexNavigator => route
          ? 'yandexnavi://build_route_on_map?lat_to=$lat&lon_to=$lon'
          : 'yandexnavi://show_point_on_map?lat=$lat&lon=$lon&zoom=$_zoom',
      appleMaps => webUri(action, to).toString(),
    });
  }

  /// Browser fallback. Yandex Navigator has no web version, so it falls back to Yandex Maps.
  Uri webUri(MapAction action, MapDestination to) {
    final lat = _n(to.latitude), lon = _n(to.longitude);
    final route = action == MapAction.route;
    return switch (this) {
      dgis => Uri.https('2gis.ru', route ? '/directions/tab/car/points/|$lon,$lat' : '/geo/$lon,$lat'),
      googleMaps => route
          ? Uri.https('www.google.com', '/maps/dir/', {'api': '1', 'destination': '$lat,$lon'})
          : Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': '$lat,$lon'}),
      yandexMaps || yandexNavigator => Uri.https('yandex.ru', '/maps/',
          route ? {'rtext': '~$lat,$lon', 'rtt': 'auto'} : {'pt': '$lon,$lat', 'z': '$_zoom'}),
      appleMaps => Uri.https('maps.apple.com', '/', route ? {'daddr': '$lat,$lon', 'dirflg': 'd'} : {'ll': '$lat,$lon', 'q': '$lat,$lon'}),
    };
  }

  /// Street-level zoom for a shown point.
  static const _zoom = 16;

  /// Fixed six decimals (about 10 cm): never exponent notation.
  static String _n(double v) => v.toStringAsFixed(6);
}
