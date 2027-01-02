import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_pro/beauty/workspaces.dart';
import 'package:zangar_push/zangar_push.dart';
import 'package:zangar_workspaces/zangar_workspaces.dart';

/// A membership answer under the test's control; [gate] keeps it pending.
class FakeProbe implements MembershipProbe {
  FakeProbe(this.result, {this.gate});
  MembershipResult result;
  Future<void>? gate;
  int calls = 0;

  @override
  Future<MembershipResult> check() async {
    calls++;
    await gate;
    return result;
  }
}

/// The Beauty service as Pro sees it: canned JSON per path, the specialist actions applied, and a request log.
class FakeBeauty {
  FakeBeauty({this.withClient = false, this.empty = false});

  bool withClient;
  bool empty;
  bool offline = false;
  Future<void>? readGate;
  bool available = true;

  /// A salon promo code on every visit.
  int discount = 0;

  /// "METHOD /path" to the refusal the server answers with.
  final refusals = <String, (int, String)>{};
  final log = <String>[];

  /// The specialist's own hours; empty means the salon's.
  List<Map<String, Object?>> ownDays = [];
  List<Map<String, Object?>> ownBreaks = [];
  List<Map<String, Object?>> timeOff = [];

  /// Page size of the appointment list; small values make the client page through it.
  int pageSize = 200;
  String proRole = 'granted';
  final statuses = {'1': 'assigned', '2': 'accepted', '3': 'completed', '4': 'no_show'};
  int unread = 1;

  /// The event the feed names for the first visit.
  String action = 'assign';

  late final api = BeautyProApi(baseUrl: 'http://beauty', send: send);

  BeautyWorkspace workspace({
    Membership homeServices = Membership.notMember,
    Membership beauty = Membership.member,
    Future<void>? homeGate,
    Future<void>? beautyGate,
  }) => BeautyWorkspace(
    api: api,
    pushApi: PushApi(baseUrl: 'http://beauty', send: send),
    probe: FakeProbe(MembershipResult(beauty, name: 'Студия «Лаванда»'), gate: beautyGate),
    homeServicesProbe: FakeProbe(MembershipResult(homeServices, name: 'ТОО «Мастер»'), gate: homeGate),
    store: SecureWorkspaceStore(InMemoryStore()),
  );

  static String at(int days, int hour, [int minute = 0]) {
    final now = CityTime.now();
    return CityTime.toWire(DateTime(now.year, now.month, now.day + days, hour, minute));
  }

  Map<String, Object?> visit(String id) {
    final (days, hour, title, price, from) = switch (id) {
      '1' => (0, 12, 'Окрашивание волос', 24000, true),
      '2' => (0, 16, 'Стрижка и укладка', 9000, false),
      '3' => (0, 9, 'Маникюр с покрытием', 7000, false),
      _ => (-1, 15, 'Уход за лицом', 12000, false),
    };
    return {
      'id': id,
      'appointmentNumber': 'BT-204$id',
      'promoCode': discount > 0 ? 'SPRING' : null,
      'discountTenge': discount,
      'status': statuses[id],
      'serviceId': 's$id',
      'serviceTitle': title,
      'specialistId': 'm1',
      'specialistName': 'Асель',
      'priceType': from ? 'from' : 'fixed',
      'priceFromTenge': price,
      'durationMinutes': 90,
      'slotStart': at(days, hour),
      'slotEnd': at(days, hour + 1, 30),
      'version': 3,
      'paymentStatus': id == '3' ? 'succeeded' : 'not_selected',
      'paymentMethod': id == '3' ? 'cash' : null,
      'reviewed': id == '3',
      'items': [
        {
          'serviceId': 's$id',
          'title': title,
          'priceType': from ? 'from' : 'fixed',
          'priceFromTenge': price,
          'durationMinutes': 90,
          'bufferMinutes': 15,
        },
      ],
      if (withClient) 'clientName': 'Айгерим С.',
      if (withClient) 'clientPhoneMasked': '+7 *** *** 12 34',
    };
  }

  static const _actions = {
    'accept': 'accepted',
    'decline': 'confirmed',
    'start': 'in_progress',
    'complete': 'completed',
  };

  Object? _answer(String method, String path, http.Request request) {
    final visitPath = RegExp(r'^/api/v1/pro/appointments/(\w+)(?:/(\w+))?$').firstMatch(path);
    if (visitPath != null) {
      final id = visitPath.group(1)!, action = visitPath.group(2);
      if (action != null) statuses[id] = _actions[action]!;
      return visit(id);
    }
    return switch ('$method $path') {
      'GET /api/v1/pro/me' => {
        'id': 'm1',
        'name': 'Асель Мухамедова',
        'partnerId': 'p1',
        'partnerName': 'Студия «Лаванда»',
        'city': 'Алматы',
        'active': true,
        'available': available,
        'verified': true,
        'restricted': false,
      },
      'PUT /api/v1/pro/availability' => _setAvailable(request),
      'GET /api/v1/pro/appointments' => _page(request),
      'GET /api/v1/pro/schedule' => {'days': ownDays, 'breaks': ownBreaks, 'timeOff': timeOff},
      'POST /api/v1/pro/invite/accept' => {'partnerName': 'Студия «Лаванда»', 'proRole': proRole},
      'GET /api/v1/pro/reviews' => [
        if (!empty) ...[
          {
            'id': 'r1',
            'rating': 5,
            'comment': 'Всё отлично, спасибо!',
            'serviceTitle': 'Маникюр с покрытием',
            'specialistName': 'Асель',
            'published': true,
            'createdAt': at(-1, 10),
          },
          {
            'id': 'r2',
            'rating': 4,
            'comment': 'Аккуратно и вовремя',
            'serviceTitle': 'Стрижка и укладка',
            'specialistName': 'Асель',
            'published': true,
            'createdAt': at(-3, 18),
          },
          {
            'id': 'r3',
            'rating': 1,
            'comment': null,
            'serviceTitle': 'Уход за лицом',
            'specialistName': 'Асель',
            'published': false,
            'createdAt': at(-5, 18),
          },
        ],
      ],
      'GET /api/v1/pro/notifications' => {
        'unread': empty ? 0 : unread,
        'items': [
          if (!empty) ...[
            {
              'id': 2,
              'appointmentId': '1',
              'appointmentNumber': 'BT-2041',
              'serviceTitle': 'Окрашивание волос',
              'action': action,
              'status': 'assigned',
              'at': at(0, 0),
              'read': unread == 0,
            },
            {
              'id': 1,
              'appointmentId': '4',
              'appointmentNumber': 'BT-2044',
              'serviceTitle': 'Уход за лицом',
              'action': 'no_show',
              'status': 'no_show',
              'at': at(-1, 16),
              'read': true,
            },
          ],
        ],
      },
      'POST /api/v1/pro/notifications/read' => _read(),
      'GET /api/v1/public/salons/p1' => {
        'salon': {'id': 'p1', 'addressText': 'ул. Примерная, 10'},
        'workingHours': [
          for (var d = 1; d <= 6; d++) {'weekday': d, 'startTime': '10:00', 'endTime': '19:00'},
        ],
      },
      'GET /api/v1/notifications/preferences' => {'pushEnabled': true},
      _ => null,
    };
  }

  /// The server answers ordered by start.
  List<Map<String, Object?>> _byStart() => [
    if (!empty)
      for (final id in statuses.keys)
        if (statuses[id] != 'confirmed') visit(id),
  ]..sort((a, b) => (a['slotStart']! as String).compareTo(b['slotStart']! as String));

  List<Map<String, Object?>> _page(http.Request request) {
    final page = int.parse(request.url.queryParameters['page'] ?? '0');
    return _byStart().skip(page * pageSize).take(pageSize).toList();
  }

  Object _setAvailable(http.Request request) {
    available = (jsonDecode(request.body) as Map)['available'] as bool;
    return const <String, Object?>{};
  }

  Object _read() {
    unread = 0;
    return const <String, Object?>{};
  }

  Future<http.Response> send(http.BaseRequest Function() build) async {
    final request = build() as http.Request;
    final key = '${request.method} ${request.url.path}';
    log.add(request.url.hasQuery ? '$key?${request.url.query}' : key);
    if (offline) throw http.ClientException('offline');
    if (request.method == 'GET' && readGate != null) await readGate;
    final refusal = refusals[key];
    if (refusal != null) return http.Response(jsonEncode({'code': refusal.$2}), refusal.$1);
    final body = _answer(request.method, request.url.path, request);
    if (body == null) return http.Response('{"code":"not_found"}', 404);
    final page = int.parse(request.url.queryParameters['page'] ?? '0');
    final more = request.url.path == '/api/v1/pro/appointments' && _byStart().length > (page + 1) * pageSize;
    return http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      200,
      headers: {'content-type': 'application/json', 'x-has-next': '$more'},
    );
  }
}
