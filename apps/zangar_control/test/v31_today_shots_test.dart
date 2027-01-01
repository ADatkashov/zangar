import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/applications/applications_api.dart';
import 'package:zangar_control/disputes/models.dart';
import 'package:zangar_control/events/events_api.dart';
import 'package:zangar_control/orders/orders_api.dart';
import 'package:zangar_control/orders/orders_page_api.dart';
import 'package:zangar_control/reviews/reviews_api.dart' show ControlReview;
import 'package:zangar_control/shell/app_settings.dart';
import 'package:zangar_control/shell/control_backends.dart';
import 'package:zangar_control/shell/control_domain.dart';
import 'package:zangar_control/shell/control_shell.dart';
import 'package:zangar_control/shell/insights_api.dart';
import 'package:zangar_control/support/support_api.dart';
import 'package:zangar_control/support/support_sla_api.dart';

import 'catalog_test.dart' show FakeAccountSecurity, FakeCatalog;
import 'onboarding_test.dart' show FakePartners;
import 'reviews_test.dart' show FakeReviews;
import 'support/admin_fakes.dart';
import 'support/notice_fakes.dart';
import 'support/shot.dart';
import 'support_test.dart' show FakeSupport;
import 'ui_test.dart' show FakeApi;
import 'wiring_screens_test.dart' show FakePage, FakeRequests;

/// V3.1 Today frames: 127:245600 (desktop 1440x900) and 127:245682 (phone). All data below is synthetic.
final _now = DateTime.now();
DateTime _ago(Duration d) => almaty(_now.subtract(d));
DateTime almaty(DateTime t) {
  final w = t.toUtc().add(const Duration(hours: 5));
  return DateTime(w.year, w.month, w.day, w.hour, w.minute);
}

ControlOrder _order(int n, String status, String title, Duration age, {Duration? slotAgo}) => ControlOrder(
  id: 'o$n', orderNumber: 'Z-10104$n', status: status, serviceTitle: title, partnerName: 'СанТехПро',
  slot: _ago(slotAgo ?? -const Duration(days: 1)), street: 'Абая 10', apartment: '25', createdAt: _ago(age),
);

class _Orders extends FakeNoticeOrders implements DashboardApi, InsightsApi, EventsApi {
  @override
  Future<List<ControlOrder>> list({String? status, String? specialistId}) async => [
    _order(1, 'in_progress', 'Сантехника: замена крана', const Duration(days: 1), slotAgo: const Duration(hours: 6)),
    _order(2, 'accepted', 'Уборка квартиры', const Duration(hours: 3)),
    _order(3, 'en_route', 'Электрика', const Duration(hours: 2)),
    _order(4, 'completed', 'Уборка квартиры', const Duration(hours: 5)),
    _order(5, 'cancelled', 'Электрика', const Duration(days: 2)),
  ];

  @override
  Future<DashboardSummary> dashboard() async => (
    asOf: almaty(_now), needsAttention: 1, clients: 128, partners: 12,
    buckets: [
      for (var d = 0; d < 30; d++) (daysAgo: d, hour: 10, status: d.isEven ? 'completed' : 'accepted', orders: 1 + d % 4),
    ],
  );

  @override
  Future<DashboardInsights> insights({required int days, required int ago}) async =>
      (paidOrders: 9, turnoverTenge: 214000, reviews: 6, rating: 4.6, cities: [(city: 'Алматы', orders: 7), (city: 'Астана', orders: 3)]);

  @override
  Future<EventPage> platformEvents({required int days, String severity = '', int limit = 50, int offset = 0}) async {
    final rows = <PlatformEvent>[
      (id: 'e1', kind: 'order', code: 'dispute_opened', severity: 'warning', refId: 'o1', at: _ago(const Duration(minutes: 20))),
      (id: 'e2', kind: 'partner', code: 'partner_registered', severity: 'info', refId: 'p9', at: _ago(const Duration(minutes: 49))),
      (id: 'e3', kind: 'order', code: 'payment_confirmed', severity: 'info', refId: 'o4', at: _ago(const Duration(minutes: 66))),
      (id: 'e4', kind: 'order', code: 'cancel', severity: 'info', refId: 'o5', at: _ago(const Duration(minutes: 91))),
      (id: 'e5', kind: 'order', code: 'complete', severity: 'confirmation', refId: 'o4', at: _ago(const Duration(minutes: 119))),
      (id: 'e6', kind: 'order', code: 'review', severity: 'info', refId: 'o4', at: _ago(const Duration(hours: 26))),
      (id: 'e7', kind: 'order', code: 'problem_reported', severity: 'warning', refId: 'o1', at: _ago(const Duration(hours: 28))),
    ];
    final items = [for (final e in rows) if (severity.isEmpty || e.severity == severity) e];
    return (total: items.length, counts: (critical: 0, warning: 2, confirmation: 1, info: 4), items: items.take(limit).toList());
  }
}

class _Page extends FakePage {
  @override
  Future<OrderRowsPage> page({String? status, String? city, String? offerId, String? specialistId, DateTime? from, DateTime? to, bool? problem, String query = '', int page = 1, int size = 20, String? group}) async => const OrderRowsPage(
    page: 1, size: 1, total: 40, problems: 1, items: [],
    summary: OrderSummaryCounts(all: 40, created: 3, assigned: 5, inWork: 6, completed: 22, cancelled: 4, problems: 1, completedToday: 4, cancelledToday: 1),
  );
}

class _Sla implements SupportSlaApi {
  SupportQueueItem _item(int n, String priority, String message, int minutes) => SupportQueueItem(
    id: 's$n', category: 'payment', priority: priority, status: 'open', message: message, orderNumber: 'Z-10104$n',
    createdAt: _now.subtract(Duration(hours: 20 + n)), dueAt: _now.add(Duration(minutes: minutes)),
    overdue: minutes < 0, minutesLeft: minutes,
  );

  @override
  Future<SupportQueuePage> queue({String? status, String? priority, String? assignee, bool? overdue, String query = '', int limit = 20, int offset = 0}) async => (
    total: 2,
    counts: (open: 7, answered: 0, overdue: 2, unassigned: 1, mine: 0),
    items: [_item(9, 'high', 'Двойная оплата за уборку', -125)],
  );

  @override
  Future<SupportSla> sla({int days = 30}) async => (
    total: 7, open: 7, answered: 0, overdue: 2, unassignedOpen: 1, averageFirstResponseMinutes: 30, withinSlaPercent: 80,
    byPriority: const <({String priority, int slaMinutes, int open, int overdue})>[],
  );

  @override
  Future<SupportQueueItem> assign(String id, String? assigneeSubject) => throw UnimplementedError();
  @override
  Future<SupportQueueItem> setPriority(String id, String priority) => throw UnimplementedError();
}

class _Support extends FakeSupport implements SupportSlaProvider {
  _Support() : super([
    for (var i = 0; i < 7; i++)
      SupportRequest(id: 's$i', category: 'payment', message: 'Вопрос по оплате', createdAt: _ago(Duration(hours: 4 + i * 4))),
  ]);
  @override
  final SupportSlaApi sla = _Sla();
}

Dispute _dispute(int n, Duration age) => Dispute(
  id: 'd$n', bookingId: 'o$n', reason: 'quality', description: 'Качество', status: DisputeStatus.open, createdAt: _ago(age),
);

ApplicationsApi _applications() => ApplicationsApi(
  baseUrl: 'http://x',
  send: (request) async => http.Response.bytes(
    utf8.encode(jsonEncode([
      for (var i = 0; i < 2; i++)
        {'id': 'a$i', 'status': 'SUBMITTED', 'submittedAt': _now.subtract(Duration(days: 3 - i)).toUtc().toIso8601String(), 'company': {'officialName': 'ТОО «АкваМастер»'}},
    ])),
    200,
  ),
);

Widget todayShotApp({List<ControlDomain> domains = const []}) {
  final access = makeAccess();
  access.load();
  return ControlBackends(
    specialistRequests: FakeRequests(),
    ordersPage: _Page(),
    child: ListenableBuilder(
      listenable: access,
      builder: (context, _) => ControlShell(
        api: FakeApi([_dispute(1, const Duration(days: 2)), _dispute(2, const Duration(hours: 5)), _dispute(3, const Duration(hours: 1))]),
        partners: FakePartners(),
        support: _Support(),
        catalog: FakeCatalog(),
        orders: _Orders(),
        applications: _applications(),
        reviews: FakeReviews()
          ..items = [
            for (var i = 0; i < 9; i++)
              ControlReview(
                id: 'r$i', bookingId: 'o4', orderNumber: 'Z-101044', serviceTitle: 'Уборка', partnerName: 'СанТехПро', rating: 2,
                comment: 'Отзыв', punctual: true, quality: false, tidy: true, published: false,
                createdAt: _now.subtract(Duration(hours: 10 + i * 10)).toUtc().toIso8601String(),
              ),
          ],
        access: access,
        accountSecurity: FakeAccountSecurity(),
        settings: AppSettings(),
        onSignOut: () {},
        domains: domains,
      ),
    ),
  );
}

void main() {
  for (final (name, size, mode) in [
    ('desktop', const Size(1440, 900), ThemeMode.light),
    ('phone', const Size(390, 844), ThemeMode.light),
    ('desktop-dark', const Size(1440, 900), ThemeMode.dark),
    ('desktop-full', const Size(1440, 2400), ThemeMode.light),
    ('phone-full', const Size(390, 2600), ThemeMode.light),
  ]) {
    testWidgets('capture v31 today $name', skip: !shotsEnabled, (t) async {
      await captureScreen(t, 'today-$name', todayShotApp(), logical: size, mode: mode);
    });
  }
  for (final (lang, size) in [('kk', const Size(390, 844)), ('en', const Size(1440, 900))]) {
    testWidgets('capture v31 today $lang', skip: !shotsEnabled, (t) async {
      await captureScreen(t, 'today-$lang', todayShotApp(), logical: size, locale: Locale(lang));
    });
  }
}
