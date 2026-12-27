import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:zangar_design/zangar_design.dart' show CityTime;

import '../config.dart';
import 'models.dart' show OrdersApiException;
import 'orders_api.dart' show AuthorizedSend, HttpOrdersApi, OrdersApi;

/// Where the assigned master is, while they choose to share it on the way to the order.
class MasterLocation {
  const MasterLocation({required this.latitude, required this.longitude, this.accuracyMeters, this.recordedAt});
  final double latitude;
  final double longitude;
  final double? accuracyMeters;
  final DateTime? recordedAt;

  /// Null unless the server says the master is sharing and gives a usable point.
  static MasterLocation? parse(Map<String, dynamic> j) {
    final latitude = (j['latitude'] as num?)?.toDouble();
    final longitude = (j['longitude'] as num?)?.toDouble();
    if (j['sharing'] != true || latitude == null || longitude == null) return null;
    return MasterLocation(
      latitude: latitude,
      longitude: longitude,
      accuracyMeters: (j['accuracyMeters'] as num?)?.toDouble(),
      recordedAt: CityTime.tryParse(j['recordedAt'] as String?),
    );
  }
}

/// Kept apart from [OrdersApi] like the work report. Never stored or logged: a position is personal data.
abstract class MasterLocationApi {
  /// Null while the master does not share, or when the server refuses the question.
  Future<MasterLocation?> masterLocation(String orderId);

  static MasterLocationApi? forOrders(OrdersApi api) {
    if (api is MasterLocationApi) return api as MasterLocationApi;
    if (api is HttpOrdersApi) return HttpMasterLocationApi(baseUrl: api.baseUrl, send: api.send, timeout: api.timeout);
    return null;
  }
}

class HttpMasterLocationApi implements MasterLocationApi {
  HttpMasterLocationApi({required this.baseUrl, required this.send, this.timeout = AppConfig.requestTimeout});
  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout;

  @override
  Future<MasterLocation?> masterLocation(String orderId) async {
    final url = Uri.parse('$baseUrl/api/v1/partner/booking-requests/$orderId/master-location');
    final res = await send(() => http.Request('GET', url)..headers['Accept'] = 'application/json').timeout(timeout);
    if (res.statusCode == 403 || res.statusCode == 404) return null;
    if (res.statusCode != 200) throw OrdersApiException(res.statusCode, 'http_${res.statusCode}', null);
    return MasterLocation.parse(jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>);
  }
}
