import '../booking/booking_transport.dart';
import '../booking/http_backend.dart' show HttpBackend;

/// A direction of the super app ("Home & repair", "Beauty") as the server offers it in a city.
class Vertical {
  const Vertical({required this.code, required this.title, required this.subtitle, this.icon});

  /// The direction this build always ships: the catalog of home services.
  static const homeServices = 'home_services';

  factory Vertical.fromJson(Map<String, dynamic> j) =>
      Vertical(code: j['code'] as String, title: j['title'] as String, subtitle: j['subtitle'] as String? ?? '', icon: j['icon'] as String?);

  final String code;
  final String title;
  final String subtitle;
  final String? icon;
}

/// `GET /api/v1/verticals`: which directions are switched on in a city, in the order to show them.
abstract interface class VerticalsApi {
  Future<List<Vertical>> verticals({String? city, required String lang});
}

class HttpVerticalsApi implements VerticalsApi {
  const HttpVerticalsApi(this.transport);

  factory HttpVerticalsApi.of(HttpBackend backend) => HttpVerticalsApi(BookingTransport(backend.baseUrl, backend.send, backend.timeout));

  final BookingTransport transport;

  @override
  Future<List<Vertical>> verticals({String? city, required String lang}) async {
    final query = {'lang': lang, 'city': ?city};
    final path = Uri(path: '/api/v1/verticals', queryParameters: query).toString();
    final body = await transport.json(() => transport.get(transport.uri(path))) as Map<String, dynamic>;
    return [for (final v in (body['items'] as List).cast<Map<String, dynamic>>()) Vertical.fromJson(v)];
  }
}
