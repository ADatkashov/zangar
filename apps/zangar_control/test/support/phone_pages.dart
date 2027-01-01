import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/orders/orders_api.dart';
import 'package:zangar_control/orders/orders_page_api.dart';
import 'package:zangar_control/shell/app_settings.dart';
import 'package:zangar_control/shell/control_backends.dart';
import 'package:zangar_control/shell/control_shell.dart';

import '../catalog_test.dart' show FakeCatalog;
import '../onboarding_test.dart' show FakePartners;
import '../support_test.dart' show FakeSupport;
import '../ui_test.dart' show FakeApi;
import 'admin_fakes.dart';

/// Server answers of the platform settings screens; synthetic.
const _settings = <String, Object>{
  'notifications': {
    'channels': [
      {'key': 'push', 'status': 'connected', 'note': 'Firebase Cloud Messaging sender is active'},
      {'key': 'sms', 'status': 'not_configured', 'note': 'Sign-in codes are issued by the identity provider'},
      {'key': 'email', 'status': 'not_configured', 'note': 'No email provider is connected'},
    ],
    'delivery': {'devices': 4, 'queued': 0, 'accepted': 12, 'dead': 1, 'suppressed': 0, 'lastAcceptedAt': '2026-12-22T09:30:00Z'},
    'templateTotal': 1,
    'templates': [
      {'code': 'home:client:confirm', 'app': 'client', 'event': 'confirm', 'category': 'orders', 'highPriority': true, 'silent': false, 'locales': ['en', 'kk', 'ru'], 'channels': ['push']},
    ],
  },
  'integrations': {
    'counts': {'connected': 1, 'sandbox': 2},
    'items': [
      {'key': 'maps', 'status': 'sandbox', 'provider': 'osm-public', 'note': 'Public OpenStreetMap services'},
      {'key': 'payments', 'status': 'sandbox', 'provider': 'mock', 'todayCount': 0, 'lastActivityAt': '2026-12-12T10:01:00Z', 'note': null},
      {'key': 'push', 'status': 'connected', 'provider': 'fcm', 'todayCount': 0, 'note': null},
    ],
  },
  'maintenance': {'enabled': false, 'inForce': false, 'message': null, 'window': null, 'updatedAt': '2026-12-25T15:54:00Z', 'journal': <Object>[]},
};

const _events = <String, Object>{
  'total': 2,
  'counts': {'critical': 0, 'warning': 1, 'confirmation': 1, 'info': 0},
  'items': [
    {'id': 'e1', 'kind': 'order', 'code': 'dispute_opened', 'severity': 'warning', 'refId': 'b1', 'at': '2026-12-30T14:27:00+05:00'},
    {'id': 'e2', 'kind': 'order', 'code': 'completed', 'severity': 'confirmation', 'refId': 'b2', 'at': '2026-12-30T11:05:00+05:00'},
  ],
};

OrderRowDto _row(int i, String title, String partner, String client, int price, String reason) => OrderRowDto(
  id: 'o$i',
  orderNumber: 'Z-1000${42 + i}',
  status: 'accepted',
  serviceTitle: title,
  partnerName: partner,
  clientSubject: 'sub-$i',
  clientName: client,
  slot: DateTime(2026, 12, 30 - i, 14 - i),
  createdAt: DateTime(2026, 12, 20),
  priceFrom: price,
  currency: 'KZT',
  problem: true,
  problemReason: reason,
);

class ProblemPage implements OrdersPageApi {
  ProblemPage({this.total = 4});
  final int total;
  final calls = <String>[];

  @override
  Future<OrderRowsPage> page({String? status, String? city, String? offerId, String? specialistId, DateTime? from, DateTime? to, bool? problem, String query = '', int page = 1, int size = 20, String? group}) async {
    calls.add('$problem:$city:$query:$page:$size');
    return OrderRowsPage(
      page: page,
      size: size,
      total: total,
      problems: total,
      items: [
        _row(0, 'Замена смесителя', 'СанТехПро', 'Алия Н.', 8000, 'overdue'),
        _row(1, 'Замена розетки', 'ЭлектроДом', 'Марат Т.', 6000, 'dispute'),
        _row(2, 'Генеральная уборка', 'Чисто Дом', 'Дана М.', 14000, 'overdue'),
        _row(3, 'Чистка кондиционера', 'КлиматСервис', 'Тимур Б.', 32000, 'dispute'),
      ],
      summary: OrderSummaryCounts(all: 312, created: 12, assigned: 29, inWork: 14, completed: 236, cancelled: 21, problems: total, completedToday: 9, cancelledToday: 1),
    );
  }
}

Future<http.Response> _send(http.BaseRequest Function() build) async {
  final path = build().url.path;
  if (path == '/api/v1/control/events') return http.Response.bytes(utf8.encode(jsonEncode(_events)), 200);
  final body = _settings[path.replaceFirst('/api/v1/control/settings/', '')];
  return body == null
      ? http.Response('{}', 404)
      : http.Response.bytes(utf8.encode(jsonEncode(body)), 200, headers: {'content-type': 'application/json'});
}

/// The whole Control shell over fakes, with the real HTTP platform settings client.
Widget phoneShell({OrdersPageApi? ordersPage}) {
  final access = makeAccess();
  access.load();
  return ControlBackends(
    ordersPage: ordersPage ?? ProblemPage(),
    catalog: FakeCatalog(),
    child: ListenableBuilder(
      listenable: access,
      builder: (context, _) => ControlShell(
        api: FakeApi([]),
        partners: FakePartners(),
        support: FakeSupport(),
        catalog: FakeCatalog(),
        orders: HttpControlOrdersApi(baseUrl: 'https://test', send: (build) => _send(build)),
        access: access,
        settings: AppSettings(),
        onSignOut: () {},
      ),
    ),
  );
}
