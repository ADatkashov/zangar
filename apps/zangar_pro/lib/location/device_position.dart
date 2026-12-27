import 'package:kunde_maps_sdk/kunde_maps_sdk.dart';

import 'position.dart';

/// The device GPS through the maps SDK. Foreground only: one fix on request, no stream, no background service.
class DevicePositionSource implements PositionSource {
  const DevicePositionSource([this.geolocation = const Geolocation()]);

  final Geolocation geolocation;

  @override
  Future<PositionReading> read() async {
    try {
      final problem = switch (await geolocation.access()) {
        GpsAccess.ok => null,
        GpsAccess.serviceOff => PositionProblem.serviceOff,
        GpsAccess.denied => PositionProblem.denied,
        GpsAccess.deniedForever => PositionProblem.deniedForever,
      };
      if (problem != null) return PositionReading.unavailable(problem);
      final fix = await geolocation.source.current();
      if (fix == null) return const PositionReading.unavailable(PositionProblem.noFix);
      final accuracy = fix.accuracy;
      return PositionReading(
        DevicePosition(
          fix.latitude,
          fix.longitude,
          accuracy.isFinite && accuracy >= 0 && accuracy <= 100000 ? accuracy.round() : null,
        ),
      );
    } catch (_) {
      return const PositionReading.unavailable(PositionProblem.noFix);
    }
  }
}
