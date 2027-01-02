import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

/// The Beauty service as the app sees it: canned JSON per path, and a log of what was sent.
class FakeBeauty {
  FakeBeauty({this.empty = false});

  bool empty;

  /// "METHOD /path" to the refusal the server answers with.
  final refusals = <String, (int, String)>{};
  bool offline = false;
  final log = <String>[];
  final bodies = <String, Object?>{};

  String appointmentStatus = 'pending';
  String paymentStatus = 'processing';

  /// The server sends the client's name and masked phone (only some deployments do).
  bool withClient = false;

  /// Days from today of the first two visits; captures put them on today.
  int firstDay = 1;

  /// Start hour of the second visit; a test puts it at 23 today so it is still ahead at any time of day.
  int secondHour = 14;

  /// Working days from Monday; a capture that needs Sunday open raises it to 7.
  int weekdays = 6;
  String? contactSource;
  int unread = 2;

  /// A salon promo code already applied to every visit.
  int discount = 0;

  /// The final-amount fields of the first visit; null stands for a server that does not send them.
  Map<String, Object?>? finalPrice;

  static Map<String, Object?> amounts({int? proposed, String? status, int? agreed}) =>
      {'finalPriceTenge': proposed, 'finalPriceStatus': status, 'agreedPriceTenge': agreed};

  late final api = BeautyApi(baseUrl: 'http://beauty', send: send);

  static String at(int days, int hour, [int minute = 0]) {
    final d = CityTime.now().add(Duration(days: days));
    return CityTime.toWire(DateTime(d.year, d.month, d.day, hour, minute));
  }

  Map<String, Object?> visit(String id, String status, int days, int hour, String title, String? master, int price,
          {String payment = 'not_selected', String? method}) =>
      {
        'id': id,
        'appointmentNumber': 'B-10$id',
        'status': status,
        'serviceId': 's1',
        'serviceTitle': title,
        'specialistId': master == null ? null : 'm1',
        'specialistName': master,
        'priceType': 'from',
        'priceFromTenge': price,
        'promoCode': discount > 0 ? 'SPRING' : null,
        'discountTenge': discount,
        'durationMinutes': 90,
        'slotStart': at(days, hour),
        'slotEnd': at(days, hour + 1, 30),
        'version': 3,
        'paymentStatus': payment,
        'paymentMethod': method,
        'reviewed': status == 'completed',
        'items': [
          {'serviceId': 's1', 'title': title, 'priceType': 'from', 'priceFromTenge': price, 'durationMinutes': 90, 'bufferMinutes': 15},
        ],
      };

  List<Object> get appointments => empty
      ? []
      : [
          {
            ...visit('1', appointmentStatus, firstDay, 11, 'Стрижка и укладка', 'Айгерим С.', 9000),
            ...?finalPrice,
            if (withClient) ...{'clientName': 'Алия Т.', 'clientPhoneMasked': '+7 7** *** 12 34', 'clientContactSource': contactSource},
          },
          visit('2', 'confirmed', firstDay, secondHour, 'Маникюр с покрытием', 'Дана К.', 7000),
          visit('3', 'pending', 2, 10, 'Окрашивание волос', null, 18000),
          visit('4', 'completed', -1, 15, 'Уход за лицом', 'Айгерим С.', 12000, payment: paymentStatus, method: 'transfer'),
        ];

  static const _service = {
    'id': 's1', 'title': 'Стрижка и укладка', 'description': 'Мытьё, стрижка, укладка', 'categoryId': 'c1',
    'priceType': 'from', 'priceFromTenge': 9000, 'durationMinutes': 90, 'bufferMinutes': 15, 'active': true, 'suspended': false,
  };

  /// Captures only: a price list over several of the seeded categories, as on BZ-V3-167.
  bool richServices = false;

  static const _categories = [
    ('00000000-0000-4000-8000-000000000104', 'Ногти', 'Маникюр с покрытием', 7000, 90),
    ('00000000-0000-4000-8000-000000000102', 'Волосы', 'Женская стрижка', 7000, 60),
    ('00000000-0000-4000-8000-000000000105', 'Брови', 'Оформление бровей', 5000, 30),
    ('00000000-0000-4000-8000-000000000101', 'Барбершоп', 'Укладка', 6000, 45),
  ];

  bool promoEnabled = true;
  final promoCodes = <Map<String, Object?>>[];

  Map<String, Object?> _promo(String code, Map<String, Object?> draft) => {
        'id': 'pc-$code',
        'code': code,
        'kind': draft['kind'],
        'value': draft['value'],
        'audienceRule': draft['audienceRule'],
        'startsAt': draft['startsAt'],
        'endsAt': draft['endsAt'],
        'totalLimit': draft['totalLimit'],
        'reservedTenge': 0,
        'spentTenge': 0,
        'liveRedemptions': 0,
        'active': true,
      };

  Object? _answer(String method, String path, Map<String, String> query) {
    final list = empty;
    if (path == '/partner/promo-codes' && method == 'GET') return {'enabled': promoEnabled, 'items': promoCodes};
    if (path == '/partner/promo-codes') {
      final draft = (bodies['POST $path'] as Map).cast<String, Object?>();
      final created = _promo(draft['code'] as String, draft);
      promoCodes.add(created);
      return created;
    }
    if (path.startsWith('/partner/promo-codes/')) {
      final at = promoCodes.indexWhere((c) => c['id'] == path.split('/')[3]);
      return promoCodes[at] = {...promoCodes[at], 'active': false};
    }
    if (path == '/partner/me') {
      return {'id': 'p1', 'name': 'Салон «Лаванда»', 'city': 'almaty', 'addressText': 'пр. Абая, 10', 'latitude': 43.2, 'longitude': 76.9, 'suspended': false};
    }
    if (path == '/partner/notifications') {
      return {
        'unread': list ? 0 : unread,
        'items': list
            ? []
            : [
                for (final (id, action, read) in [(2, 'cancel', false), (1, 'create', unread == 0)])
                  {'id': id, 'appointmentId': '$id', 'appointmentNumber': 'B-10$id', 'serviceTitle': 'Стрижка', 'action': action, 'status': null, 'at': at(-1, 9 + id), 'read': read || unread == 0},
              ],
      };
    }
    if (path == '/partner/notifications/read') {
      unread = 0;
      return null;
    }
    if (method == 'POST' && (path.endsWith('/logo') || path.endsWith('/photo') || path.endsWith('/gallery'))) {
      return {'uploadUrl': 'http://upload.test/put', 'expiresAt': at(0, 23), 'revision': 'r1'};
    }
    if (path.endsWith('/confirm') && (path.contains('/logo') || path.contains('/photo') || path.contains('/gallery'))) return null;
    if (path.endsWith('/gallery')) {
      return list ? [] : [{'id': 'g1', 'url': 'http://img.test/1.jpg', 'order': 0, 'available': true}];
    }
    if (path.contains('/gallery/')) return null;
    if (path == '/partner/schedule') {
      return [for (var d = 1; d <= weekdays; d++) {'weekday': d, 'startTime': '10:00:00', 'endTime': '20:00:00'}];
    }
    if (path == '/partner/appointments' && method == 'POST') return appointments.first;
    if (path == '/partner/appointments') return appointments;
    if (path.endsWith('/payment') || path.endsWith('/payment/confirm') || path.endsWith('/payment/reject')) {
      return {'status': method == 'GET' ? paymentStatus : (path.endsWith('confirm') ? 'succeeded' : 'disputed'), 'method': 'transfer', 'amountTenge': 12000, 'commissionTenge': 0};
    }
    if (path.endsWith('/final-price')) {
      final amount = (bodies['POST $path'] as Map)['amountTenge'] as int;
      finalPrice = amounts(proposed: amount, status: 'proposed', agreed: finalPrice?['agreedPriceTenge'] as int?);
      return {'status': 'created', 'method': null, 'amountTenge': 9000, 'finalPriceTenge': amount, 'finalPriceStatus': 'proposed'};
    }
    if (path.endsWith('/review')) {
      return {'rating': 5, 'comment': 'Очень понравилось', 'serviceTitle': 'Уход за лицом', 'published': true, 'createdAt': at(0, 9)};
    }
    if (path.endsWith('/reschedule-slots')) {
      return [{'start': at(0, 12), 'available': true}, {'start': at(0, 16), 'available': true}, {'start': at(0, 17), 'available': false}];
    }
    if (path == '/partner/reports/finance') {
      return {
        'from': '2026-01-01', 'to': '2026-01-31', 'currency': 'KZT', 'appointmentsTotal': 4, 'appointmentsByStatus': {'completed': 1},
        'completedVisits': list ? 0 : 1, 'completedValueTenge': list ? 0 : 12000, 'receivedPayments': list || paymentStatus != 'succeeded' ? 0 : 1,
        'receivedTenge': list || paymentStatus != 'succeeded' ? 0 : 12000, 'unpaidVisits': 0, 'unpaidValueTenge': 0, 'uniqueClients': list ? 0 : 3,
        'returningClients': list ? 0 : 1, 'days': [], 'specialists': [], 'services': [],
      };
    }
    if (path.endsWith('/schedule') && path.startsWith('/partner/specialists/')) {
      return method == 'GET'
          ? {'days': [], 'breaks': [{'weekday': 1, 'startTime': '13:00:00', 'endTime': '14:00:00'}], 'timeOff': []}
          : null;
    }
    if (path.startsWith('/partner/appointments/')) {
      final id = path.split('/')[3];
      return appointments.cast<Map<String, Object?>>().firstWhere((a) => a['id'] == id);
    }
    if (richServices && path == '/partner/services' && method == 'GET') {
      return [
        for (final (id, _, title, price, minutes) in _categories)
          {..._service, 'id': id, 'categoryId': id, 'title': title, 'priceType': 'fixed', 'priceFromTenge': price, 'durationMinutes': minutes},
      ];
    }
    if (richServices && path == '/catalog/categories') return [for (final c in _categories) {'id': c.$1, 'title': c.$2}];
    if (path == '/partner/services' && method == 'GET') {
      return list ? [] : [_service, {..._service, 'id': 's2', 'title': 'Маникюр с покрытием', 'priceType': 'fixed', 'priceFromTenge': 7000, 'active': false}];
    }
    if (path == '/catalog/categories') return [{'id': 'c1', 'title': 'Волосы'}];
    if (path.endsWith('/slots')) {
      return [
        {'start': at(0, 12), 'available': true},
        {'start': at(0, 16), 'available': true},
        {'start': at(0, 17), 'available': false},
      ];
    }
    if (path.startsWith('/catalog/services/')) {
      return {..._service, if (query['lang'] == 'kk') 'title': 'Шаш қию'};
    }
    if (path == '/partner/specialists') {
      if (method == 'POST') return _specialist('m9', 'Новый мастер');
      return list
          ? []
          : [
              _specialist('m1', 'Айгерим С.', linked: true),
              _specialist('m2', 'Дана К.', invited: true),
              _specialist('m3', 'Мадина О.', available: false),
            ];
    }
    if (path.endsWith('/invite') && method == 'POST') return {'code': 'ZB-4821-KM', 'expiresAt': at(2, 18)};
    if (path.endsWith('/time-off') && method == 'GET') {
      return list ? [] : [{'id': 't1', 'startsAt': at(3, 9), 'endsAt': at(4, 20), 'reason': 'Отпуск'}];
    }
    if (path == '/partner/reviews') {
      return list
          ? []
          : [{'rating': 5, 'comment': 'Очень понравилось', 'serviceTitle': 'Стрижка', 'specialistName': 'Айгерим С.', 'published': true, 'createdAt': at(-2, 12)}];
    }
    return null;
  }

  Map<String, Object?> _specialist(String id, String name, {bool linked = false, bool invited = false, bool available = true}) => {
        'id': id,
        'name': name,
        'active': true,
        'available': available,
        'linked': linked,
        'inviteExpiresAt': invited ? at(2, 18) : null,
        'restricted': false,
      };

  Future<http.Response> send(http.BaseRequest Function() build) async {
    final request = build() as http.Request;
    final path = request.url.path.replaceFirst('/api/v1', '');
    final key = '${request.method} $path';
    log.add(request.url.query.isEmpty ? key : '$key?${request.url.query}');
    if (request.body.isNotEmpty) bodies[key] = jsonDecode(request.body);
    if (offline) throw http.ClientException('offline');
    final refusal = refusals[key];
    if (refusal != null) return http.Response(jsonEncode({'code': refusal.$2}), refusal.$1);
    final answer = _answer(request.method, path, request.url.queryParameters);
    return http.Response.bytes(utf8.encode(answer == null ? '{}' : jsonEncode(answer)), 200);
  }
}
