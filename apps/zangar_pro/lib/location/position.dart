/// One device position. [accuracyMeters] is null when the device did not say.
class DevicePosition {
  const DevicePosition(this.latitude, this.longitude, [this.accuracyMeters]);

  final double latitude;
  final double longitude;
  final int? accuracyMeters;
}

/// Why there is no position to send.
enum PositionProblem { serviceOff, denied, deniedForever, noFix }

class PositionReading {
  const PositionReading(DevicePosition this.position) : problem = null;
  const PositionReading.unavailable(PositionProblem this.problem) : position = null;

  final DevicePosition? position;
  final PositionProblem? problem;
}

/// Where positions come from (the device GPS in the app, a fake in tests).
abstract class PositionSource {
  Future<PositionReading> read();
}

/// Where positions go. [remove] deletes the point from the server.
abstract class LocationSharingApi {
  Future<void> share(String jobId, DevicePosition position);
  Future<void> remove(String jobId);
}
