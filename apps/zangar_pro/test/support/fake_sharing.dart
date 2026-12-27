import 'dart:async';

import 'package:zangar_pro/location/position.dart';

class FakePositions implements PositionSource {
  PositionReading next = const PositionReading(DevicePosition(43.24, 76.89, 12));
  Completer<void>? gate;
  int reads = 0;

  @override
  Future<PositionReading> read() async {
    reads++;
    if (gate != null) await gate!.future;
    return next;
  }
}

class FakeLocationApi implements LocationSharingApi {
  /// What reached the server, in order: `put:<job>` / `delete:<job>`.
  final log = <String>[];
  Object? shareError;
  Object? removeError;
  Completer<void>? shareGate;

  @override
  Future<void> share(String jobId, DevicePosition position) async {
    if (shareGate != null) await shareGate!.future;
    if (shareError != null) throw shareError!;
    log.add('put:$jobId');
  }

  @override
  Future<void> remove(String jobId) async {
    if (removeError != null) throw removeError!;
    log.add('delete:$jobId');
  }
}
