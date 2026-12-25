import 'package:flutter/foundation.dart';

/// A validated point from the backend. It is the only thing a third-party map ever receives.
@immutable
class MapDestination {
  const MapDestination._(this.latitude, this.longitude);

  final double latitude;
  final double longitude;

  /// `null` when the backend has no usable point: missing, unpaired, out of range, not finite or (0, 0).
  static MapDestination? tryParse(double? latitude, double? longitude) {
    if (latitude == null || longitude == null) return null;
    if (!latitude.isFinite || !longitude.isFinite) return null;
    if (latitude.abs() > 90 || longitude.abs() > 180) return null;
    if (latitude == 0 && longitude == 0) return null;
    return MapDestination._(latitude, longitude);
  }

  @override
  bool operator ==(Object other) => other is MapDestination && other.latitude == latitude && other.longitude == longitude;

  @override
  int get hashCode => Object.hash(latitude, longitude);
}
