import '../booking/booking_transport.dart';
import '../booking/http_backend.dart' show HttpBackend;

/// The specialist's latest point while on the way (`GET /api/v1/booking-requests/{id}/master-location`).
class MasterLocation {
  const MasterLocation({required this.sharing, this.latitude, this.longitude, this.recordedAt});

  final bool sharing;
  final double? latitude;
  final double? longitude;

  /// ISO time as the server sent it.
  final String? recordedAt;

  static MasterLocation fromJson(Map<String, dynamic> j) => MasterLocation(
        sharing: j['sharing'] == true,
        latitude: (j['latitude'] as num?)?.toDouble(),
        longitude: (j['longitude'] as num?)?.toDouble(),
        recordedAt: j['recordedAt'] as String?,
      );
}

abstract interface class MasterLocationApi {
  Future<MasterLocation> masterLocation(String orderId);
}

class HttpMasterLocationApi implements MasterLocationApi {
  const HttpMasterLocationApi(this._transport);
  final BookingTransport _transport;

  @override
  Future<MasterLocation> masterLocation(String orderId) async => MasterLocation.fromJson(
      await _transport.json(() => _transport.get(_transport.uri('/api/v1/booking-requests/$orderId/master-location'))) as Map<String, dynamic>);
}

/// The location source behind the orders backend; null when this backend has none.
MasterLocationApi? masterLocationApiOf(Object api) => api is MasterLocationApi
    ? api
    : api is HttpBackend
        ? HttpMasterLocationApi(BookingTransport(api.baseUrl, api.send, api.timeout))
        : null;
