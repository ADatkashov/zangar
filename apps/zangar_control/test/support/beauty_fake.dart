import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:zangar_beauty_api/zangar_beauty_api.dart';

/// A Beauty Control service in memory: answers the real wire shapes through the real [BeautyControlApi] and records
/// every call. The values are test fixtures.
class FakeBeauty {
  FakeBeauty({this.permissions = allPermissions, this.meStatus = 200, this.rows = true});

  static const allPermissions = [
    'ADMINS_MANAGE', 'AUDIT_READ', 'ORDERS_READ', 'CLIENTS_BLOCK', 'CATALOG_WRITE', 'ANALYTICS_READ',
  ];

  /// Blocked clients by account ID, with the stored reason.
  late final blocked = <String, String>{if (rows) 'client-1': 'Test reason'};

  List<String> permissions;
  int meStatus;

  /// Whether the lists have anything in them.
  bool rows;

  /// Status and code every write answers with, when set.
  (int, String)? refuse;
  final calls = <(String, Uri, Object?)>[];
  bool salonSuspended = false;
  bool reviewPublished = false;

  late final api = BeautyControlApi(baseUrl: 'https://beauty.test', send: _send);

  List<String> get writes => [
        for (final (method, uri, _) in calls)
          if (method != 'GET') '$method ${uri.path}',
      ];

  Future<http.Response> _send(http.BaseRequest Function() build) async {
    final request = build() as http.Request;
    final body = request.body.isEmpty ? null : jsonDecode(request.body);
    calls.add((request.method, request.url, body));
    final path = request.url.path.replaceFirst('/api/v1', '');
    if (request.method != 'GET') {
      if (refuse case (final status, final code)) return _json({'code': code}, status);
      if (path.startsWith('/control/clients/')) {
        final subject = request.url.pathSegments[request.url.pathSegments.length - 2];
        if (path.endsWith('/unblock')) {
          blocked.remove(subject);
          return http.Response('', 204);
        }
        return _json(_block(subject, blocked.putIfAbsent(subject, () => (body as Map)['reason'] as String)), 200);
      }
      if (path.endsWith('/suspend')) salonSuspended = true;
      if (path.endsWith('/restore')) salonSuspended = false;
      if (path.endsWith('/publication')) reviewPublished = (body as Map)['published'] == true;
      return _json({}, 200);
    }
    if (path == '/control/me') {
      return meStatus == 200
          ? _json({'subject': 'me-1', 'role': 'super_admin', 'permissions': permissions}, 200)
          : _json({'code': 'http_$meStatus'}, meStatus);
    }
    final list = switch (path) {
      '/control/clients/blocked' => [for (final e in blocked.entries) _block(e.key, e.value)],
      '/control/partners' => [_salon()],
      '/control/appointments' => [_appointment()],
      '/control/reviews' => [_review()],
      '/control/admins' => [
          {'subject': 'op-2', 'displayName': 'Operator Two', 'role': 'support', 'active': true},
          {'subject': 'me-1', 'displayName': 'Operator One', 'role': 'super_admin', 'active': true},
        ],
      '/control/audit-log' => [
          {
            'actorSubject': 'me-1',
            'actorRole': 'super_admin',
            'action': 'partner.suspend',
            'targetType': 'partner',
            'targetId': 's1',
            'reason': 'Test reason',
            'createdAt': '2026-12-28T10:00:00Z',
          },
        ],
      _ => null,
    };
    if (list != null) {
      // The block list is empty by itself without rows, and keeps what a test then blocks.
      final items = rows || path == '/control/clients/blocked' ? list : const [];
      return _json({'total': items.length, 'items': items, 'hasNext': false, 'bootstrapSubjects': <String>[]}, 200);
    }
    if (path == '/control/analytics') return _json(_analytics(), 200);
    if (path == '/control/summary') return _json(_summary(), 200);
    if (path == '/catalog/categories') {
      return _json([
        {'id': 'c1', 'code': 'hair', 'title': 'Hair'},
        {'id': 'c2', 'code': 'nails', 'title': 'Nails'},
      ], 200);
    }
    if (path == '/control/partners/s1') return _json(_detail(), 200);
    if (path == '/control/appointments/a1') {
      return _json({
        'appointment': _appointment(),
        'history': [
          {'actorRole': 'consumer', 'action': 'create', 'toStatus': 'pending', 'at': '2026-12-28T09:00:00Z'},
        ],
      }, 200);
    }
    return _json({'code': 'http_404'}, 404);
  }

  static http.Response _json(Object body, int status) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status, headers: {'content-type': 'application/json'});

  Map<String, Object?> _block(String subject, String reason) =>
      {'subject': subject, 'reason': reason, 'blockedAt': '2026-12-28T10:00:00Z', 'blockedBy': 'me-1'};

  Map<String, Object?> _salon() => {
        'id': 's1',
        'name': 'Test Salon',
        'city': 'almaty',
        'addressText': 'Test street 1',
        'timezone': 'Asia/Almaty',
        'active': true,
        'suspended': salonSuspended,
        'suspensionReason': salonSuspended ? 'Test reason' : null,
        'specialists': 1,
        'services': 1,
        'createdAt': '2026-12-01T08:00:00Z',
      };

  Map<String, Object?> _detail() => {
        'partner': _salon(),
        'memberCount': 1,
        'schedule': [
          {'weekday': 1, 'startTime': '10:00:00', 'endTime': '19:00:00'},
        ],
        'specialists': [
          {'id': 'm1', 'name': 'Test Master', 'active': true, 'available': true, 'linked': false, 'suspended': false},
        ],
        'services': [
          {
            'id': 'v1',
            'title': 'Test Haircut',
            'categoryCode': 'hair',
            'priceType': 'from',
            'priceFromTenge': 8000,
            'durationMinutes': 60,
            'active': true,
            'suspended': false,
          },
        ],
        'appointmentsByStatus': {'pending': 1, 'completed': 2},
        'ratingAverage': 4.5,
        'ratingCount': 2,
      };

  Map<String, Object?> _appointment() => {
        'id': 'a1',
        'appointmentNumber': 'BT-0001',
        'status': 'pending',
        'serviceId': 'v1',
        'serviceTitle': 'Test Haircut',
        'specialistId': 'm1',
        'specialistName': 'Test Master',
        'priceType': 'from',
        'priceFromTenge': 8000,
        'durationMinutes': 60,
        'slotStart': '2026-12-29T10:00:00+05:00',
        'slotEnd': '2026-12-29T11:00:00+05:00',
        'version': 1,
        'partnerId': 's1',
        'partnerName': 'Test Salon',
        'city': 'almaty',
      };

  Map<String, Object?> _review() => {
        'id': 'r1',
        'partnerName': 'Test Salon',
        'appointmentNumber': 'BT-0001',
        'rating': 4,
        'comment': 'Test comment',
        'serviceTitle': 'Test Haircut',
        'specialistName': 'Test Master',
        'published': reviewPublished,
        'createdAt': '2026-12-28T12:00:00Z',
      };

  Map<String, Object?> _analytics() => {
        'from': '2026-12-23',
        'to': '2026-12-29',
        'city': null,
        'currency': 'KZT',
        'uniqueClients': 4,
        'returningClients': 1,
        'days': [
          for (var i = 0; i < 7; i++)
            {
              'date': '2026-12-${23 + i}',
              'appointments': i % 3,
              'completed': i % 2,
              'cancelled': i == 1 ? 1 : 0,
              'declined': 0,
              'noShow': 0,
              'receivedTenge': i * 1000,
            },
        ],
        'topSalons': rows
            ? [
                {'partnerId': 's1', 'name': 'Test Salon', 'appointments': 6, 'completed': 3, 'receivedTenge': 16000},
              ]
            : const [],
      };

  Map<String, Object?> _summary() => {
        'appointmentsTotal': 6,
        'appointmentsByStatus': {'pending': 1, 'confirmed': 2, 'completed': 3},
        'confirmedPayments': 2,
        'confirmedRevenueTenge': 16000,
        'partners': 3,
        'suspendedPartners': 1,
        'specialists': 5,
        'suspendedSpecialists': 0,
        'services': 9,
        'suspendedServices': 0,
        'unpublishedReviews': 2,
      };
}
