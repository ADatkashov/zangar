import 'package:http/http.dart' as http;

import '../disputes/disputes_api.dart';
import '../net/control_timeouts.dart';

/// Where the assigned master is, shared only while they are on the way or working.
class MasterLocation {
  const MasterLocation({required this.latitude, required this.longitude, this.accuracyMeters, required this.recordedAt});

  final double latitude;
  final double longitude;
  final int? accuracyMeters;

  /// City wall time, like every other time of the console.
  final DateTime recordedAt;

  /// Null unless the server says the master shares a position now.
  static MasterLocation? fromJson(Object? json) {
    if (json is! Map || json['sharing'] != true) return null;
    final latitude = json['latitude'], longitude = json['longitude'], recordedAt = json['recordedAt'];
    if (latitude is! num || longitude is! num || recordedAt is! String) return null;
    return MasterLocation(
      latitude: latitude.toDouble(),
      longitude: longitude.toDouble(),
      accuracyMeters: (json['accuracyMeters'] as num?)?.round(),
      recordedAt: HttpDisputesApi.wall(recordedAt),
    );
  }
}

/// `GET /control/orders/{id}/master-location` (permission ORDERS_READ).
class MasterLocationApi {
  MasterLocationApi({required this.baseUrl, required this.send, this.timeout = ControlTimeouts.standard});

  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout;

  Future<MasterLocation?> read(String orderId) async => MasterLocation.fromJson(
    await controlJson(
      send,
      timeout,
      () => http.Request('GET', Uri.parse('$baseUrl/api/v1/control/orders/${Uri.encodeComponent(orderId)}/master-location')),
    ),
  );
}
