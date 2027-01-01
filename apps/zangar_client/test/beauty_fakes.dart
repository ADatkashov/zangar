import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_client/beauty/beauty_module.dart';
import 'package:zangar_client/checkout/location.dart';
import 'package:zangar_client/verticals/verticals_api.dart';

import 'booking_test.dart' show FakeBackend, electrician;

/// Home Services fake whose server also offers Beauty.
class BeautyEnabledBackend extends FakeBackend implements VerticalsApi {
  BeautyEnabledBackend({this.beauty = true}) : super(services: [electrician]);
  final bool beauty;

  @override
  Future<List<Vertical>> verticals({String? city, required String lang}) async => [
        const Vertical(code: Vertical.homeServices, title: 'Дом и ремонт', subtitle: 'Мастера на дом', icon: 'home'),
        if (beauty) const Vertical(code: 'beauty', title: 'Красота', subtitle: 'Салоны и мастера', icon: 'beauty'),
      ];
}

class NoLocation implements LocationSource {
  const NoLocation([this.status = LocationStatus.denied]);
  final LocationStatus status;
  @override
  Future<LocationResult> current() async => status == LocationStatus.ok
      ? const LocationResult(LocationStatus.ok, latitude: 43.24, longitude: 76.91)
      : LocationResult(status);
}

Map<String, dynamic> salonCard({String id = 's1', String name = 'Salon Aru', double? rating = 4.9, int count = 12}) => {
      'id': id,
      'name': name,
      'city': 'almaty',
      'addressText': 'пр. Абая, 10',
      'latitude': 43.238,
      'longitude': 76.945,
      'logoUrl': null,
      'photoUrl': null,
      'ratingAverage': rating,
      'ratingCount': count,
      'minPriceTenge': 5000,
      'categoryCodes': ['hair'],
      'distanceMeters': null,
    };

Map<String, dynamic> offer(String id, String title, int price, int minutes, {String type = 'fixed'}) => {
      'id': id,
      'categoryId': 'c1',
      'categoryCode': 'hair',
      'title': title,
      'description': '',
      'priceType': type,
      'priceFromTenge': price,
      'currency': 'KZT',
      'durationMinutes': minutes,
      'bufferMinutes': 0,
      'imageUrl': null,
    };

Map<String, dynamic> appointment({
  String id = 'a1',
  String status = 'confirmed',
  String start = '2026-12-05T14:00:00+05:00',
  bool reviewed = false,
  String? completionConfirmedAt,
}) =>
    {
      'id': id,
      'appointmentNumber': 'BK-101',
      'status': status,
      'serviceId': 'o1',
      'serviceTitle': 'Женская стрижка',
      'partnerId': 's1',
      'partnerName': 'Salon Aru',
      'city': 'almaty',
      'specialistId': 'm1',
      'specialistName': 'Дана',
      'priceType': 'fixed',
      'priceFromTenge': 6000,
      'currency': 'KZT',
      'durationMinutes': 45,
      'bufferMinutes': 0,
      'slotStart': start,
      'slotEnd': start.replaceFirst('T14:00', 'T14:45'),
      'version': 3,
      'completionConfirmedAt': completionConfirmedAt,
      'consumerCancelReason': null,
      'addressText': 'пр. Абая, 10',
      'latitude': 43.238,
      'longitude': 76.945,
      'paymentStatus': 'not_selected',
      'paymentMethod': null,
      'reviewed': reviewed,
      'items': [
        {'serviceId': 'o1', 'title': 'Женская стрижка', 'priceType': 'fixed', 'priceFromTenge': 6000, 'durationMinutes': 45, 'bufferMinutes': 0},
      ],
    };

/// An in-memory Beauty service behind the real client: requests are recorded, answers are the server's shapes.
class FakeBeauty {
  Map<String, dynamic>? ownReview;
  int failVisitReads = 0;
  List<Map<String, dynamic>> signals = [];
  final List<http.BaseRequest> requests = [];
  final List<Map<String, dynamic>> bodies = [];
  List<Map<String, dynamic>> salons = [salonCard(), salonCard(id: 's2', name: 'Barber Club', rating: null, count: 0)];
  List<Map<String, dynamic>> appointments = [];

  /// The page the fake server serves, whatever size is asked.
  int pageSize = 50;
  List<Map<String, dynamic>> favorites = [];
  List<Map<String, dynamic>> notices = [];
  List<String> slots = ['2026-12-05T16:00:00+05:00', '2026-12-05T17:00:00+05:00'];
  List<Map<String, dynamic>> reviews = [
    {'id': 'r1', 'rating': 5, 'punctual': true, 'quality': true, 'tidy': true, 'comment': 'Отличный мастер', 'serviceTitle': 'Женская стрижка', 'specialistName': 'Дана', 'createdOn': '2026-11-30'},
  ];
  Map<String, dynamic> payment = {'appointmentId': 'a1', 'status': 'not_selected', 'method': null, 'amountTenge': 6000, 'rejectionReason': null};

  /// When set, every request fails to reach the server.
  bool offline = false;

  /// `METHOD /path` to an error code answered with 409.
  final Map<String, String> failures = {};

  int count(String method, String path) => requests.where((r) => r.method == method && r.url.path == '/api/v1$path').length;

  BeautyModule module({LocationSource location = const NoLocation()}) =>
      BeautyModule(ClientBeautyApi(BeautyTransport(baseUrl: 'https://beauty.test', send: send)), location: location);

  Future<http.Response> send(http.BaseRequest Function() build) async {
    final r = build() as http.Request;
    requests.add(r);
    if (offline) throw http.ClientException('offline');
    final path = r.url.path.replaceFirst('/api/v1', '');
    final body = r.body.isEmpty ? <String, dynamic>{} : jsonDecode(r.body) as Map<String, dynamic>;
    bodies.add(body);
    final failure = failures['${r.method} $path'];
    if (failure != null) return _json({'code': failure}, 409);
    return _route(r.method, path, r.url.queryParameters, body);
  }

  http.Response _json(Object? value, [int status = 200]) =>
      http.Response.bytes(utf8.encode(jsonEncode(value)), status, headers: {'content-type': 'application/json'});

  /// The server's switch for the direction.
  bool enabled = true;
  Map<String, dynamic> policy = {'cancellable': true, 'reschedulable': true, 'until': '2026-12-05T12:00:00+05:00'};

  /// The `beauty.promo_codes` switch.
  bool promoEnabled = false;
  static const _promoCode = 'SPRING';

  Map<String, dynamic> _quote(int amount) => {
        'code': _promoCode,
        'kind': 'fixed',
        'orderAmountTenge': amount,
        'discountTenge': 1000,
        'platformFundedTenge': 0,
        'businessFundedTenge': 1000,
        'payableTenge': amount - 1000,
        'funding': 'business',
        'indicative': false,
      };

  http.Response _route(String method, String path, Map<String, String> query, Map<String, dynamic> body) {
    if (path == '/consumer/promo-availability') return _json({'enabled': promoEnabled});
    if (path == '/consumer/promo-quote') {
      return body['code'] == _promoCode ? _json(_quote(6000)) : _json({'code': 'promo_not_found'}, 422);
    }
    if (path == '/public/status') return _json({'enabled': enabled});
    if (path == '/consumer/client-contact') return http.Response('', 204);
    if (path.endsWith('/slots')) return _json([for (final s in slots) {'start': s, 'available': true}]);
    if (path.endsWith('/next-slot')) return _json({'start': '2026-12-07T10:00:00+05:00'});
    if (path.endsWith('/specialists')) return _json([{'id': 'm1', 'name': 'Дана', 'photoUrl': null}]);
    if (path.endsWith('/cancellation-policy')) return _json(policy);
    if (path.endsWith('/reschedule-slots')) return _json([for (final s in slots) {'start': s, 'available': true}]);
    if (path == '/public/categories') {
      const codes = ['hair', 'barber', 'nails', 'coloring', 'brows_lashes', 'makeup', 'massage_body', 'facial'];
      const titles = ['Волосы', 'Барбер', 'Ногти', 'Окрашивание', 'Брови', 'Макияж', 'SPA', 'Уход'];
      return _json([for (var i = 0; i < codes.length; i++) {'id': 'c${i + 1}', 'code': codes[i], 'title': titles[i], 'sortOrder': i}]);
    }
    if (path == '/public/salons') {
      final q = query['query']?.toLowerCase();
      final found = [for (final s in salons) if (q == null || (s['name'] as String).toLowerCase().contains(q)) s];
      return _json({'city': 'almaty', 'total': found.length, 'items': found, 'hasNext': false});
    }
    if (path.endsWith('/reviews') && path.startsWith('/public/')) {
      return _json({'ratingAverage': 5.0, 'total': reviews.length, 'items': reviews, 'hasNext': false});
    }
    if (path.startsWith('/public/salons/')) {
      return _json({
        'salon': salonCard(id: path.split('/').last),
        'timezone': 'Asia/Almaty',
        'workingHours': [for (var d = 1; d <= 7; d++) {'weekday': d, 'startTime': '09:00:00', 'endTime': '21:00:00'}],
        'gallery': <String>[],
        'services': [offer('o1', 'Женская стрижка', 6000, 45), offer('o2', 'Укладка', 4000, 30, type: 'from')],
        'specialists': [{'id': 'm1', 'name': 'Дана', 'photoUrl': null}],
      });
    }
    if (path == '/consumer/appointments' && method == 'GET') {
      final from = (int.parse(query['page'] ?? '0')) * pageSize;
      final page = _json(appointments.skip(from).take(pageSize).toList());
      return http.Response.bytes(page.bodyBytes, 200, headers: {...page.headers, 'x-has-next': '${appointments.length > from + pageSize}'});
    }
    if (path == '/consumer/appointments' && method == 'POST') {
      final created = appointment(id: 'new', status: 'pending', start: body['slotStart'] as String);
      appointments = [created, ...appointments];
      return _json(created, 201);
    }
    final visit = RegExp(r'^/consumer/appointments/([^/]+)(/.*)?$').firstMatch(path);
    if (visit != null) return _visit(method, visit[1]!, visit[2] ?? '', body);
    if (path == '/consumer/favorites/salons') return _json(favorites);
    if (path.startsWith('/consumer/favorites/salons/')) {
      final id = path.split('/').last;
      favorites = method == 'PUT' ? [salonCard(id: id)] : [for (final f in favorites) if (f['id'] != id) f];
      return http.Response('', 204);
    }
    if (path == '/consumer/realtime/events') return _json({'events': signals, 'cursor': '1', 'reset': false});
    if (path == '/me/notifications') return _json({'unread': notices.where((n) => n['read'] != true).length, 'items': notices});
    if (path == '/me/notifications/read') {
      notices = [for (final n in notices) {...n, 'read': true}];
      return http.Response('', 204);
    }
    if (path == '/pro/invite/accept') {
      return _json({'id': 'm1', 'name': 'Дана', 'partnerName': 'Salon Aru', 'proRole': 'granted'});
    }
    return _json({'code': 'not_found'}, 404);
  }

  http.Response _visit(String method, String id, String action, Map<String, dynamic> body) {
    final index = appointments.indexWhere((a) => a['id'] == id);
    if (index < 0) return _json({'code': 'not_found'}, 404);
    final visit = {...appointments[index]};
    switch ((method, action)) {
      case ('PUT', '/promo'):
        if (body['code'] != _promoCode) return _json({'code': 'promo_not_found'}, 422);
        appointments[index] = {...visit, 'promoCode': _promoCode, 'discountTenge': 1000, 'payableTenge': 5000};
        return _json(_quote(6000));
      case ('DELETE', '/promo'):
        appointments[index] = {...visit, 'promoCode': null, 'discountTenge': 0, 'payableTenge': 6000};
        return http.Response('', 204);
      case ('GET', ''):
        if (failVisitReads > 0) {
          failVisitReads--;
          return _json({'code': 'unavailable'}, 503);
        }
        return _json(visit);
      case ('POST', '/final-price/accept'):
        visit['finalPriceStatus'] = 'accepted';
        visit['agreedPriceTenge'] = body['amountTenge'];
        appointments[index] = visit;
        return _json(payment);
      case ('POST', '/final-price/decline'):
        visit['finalPriceStatus'] = 'declined';
        appointments[index] = visit;
        return _json(payment);
      case ('POST', '/cancel'):
        visit['status'] = 'cancelled';
        visit['consumerCancelReason'] = body['reason'];
      case ('POST', '/reschedule'):
        visit['slotStart'] = body['slotStart'];
        visit['slotEnd'] = body['slotStart'];
      case ('POST', '/confirm-completion'):
        visit['completionConfirmedAt'] = '2026-12-05T16:00:00+05:00';
      case ('GET', '/review'):
        return ownReview == null
            ? _json({'code': 'review_not_found'}, 404)
            : _json(ownReview!);
      case ('POST', '/review'):
        visit['reviewed'] = true;
        appointments[index] = visit;
        return _json({}, 201);
      case ('GET', '/payment'):
        return _json(payment);
      case ('PUT', '/payment'):
        payment = {...payment, 'status': 'created', 'method': body['method']};
        return _json(payment);
      case ('POST', '/payment/claim'):
        payment = {...payment, 'status': 'processing'};
        return _json(payment);
      default:
        return _json({'code': 'not_found'}, 404);
    }
    appointments[index] = visit;
    return _json(visit);
  }
}
