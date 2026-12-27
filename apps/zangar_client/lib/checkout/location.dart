import 'package:geolocator/geolocator.dart';

enum LocationStatus { ok, denied, deniedForever, serviceOff, unavailable }

class LocationResult {
  const LocationResult(this.status, {this.latitude, this.longitude});
  final LocationStatus status;
  final double? latitude;
  final double? longitude;

  bool get hasValidPoint {
    final lat = latitude, lon = longitude;
    return lat != null && lon != null && lat.isFinite && lon.isFinite && lat.abs() <= 90 && lon.abs() <= 180;
  }
}

/// The phone's current position. The permission is asked only when the user taps "my location".
abstract interface class LocationSource {
  Future<LocationResult> current();
}

class SystemLocationSource implements LocationSource {
  const SystemLocationSource();

  @override
  Future<LocationResult> current() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return const LocationResult(LocationStatus.serviceOff);
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return const LocationResult(LocationStatus.denied);
      if (permission == LocationPermission.deniedForever) return const LocationResult(LocationStatus.deniedForever);
      final p = await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 15)));
      return LocationResult(LocationStatus.ok, latitude: p.latitude, longitude: p.longitude);
    } on Object {
      return const LocationResult(LocationStatus.unavailable);
    }
  }
}
