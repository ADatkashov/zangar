import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/applications/applications_api.dart';
import 'package:zangar_control/disputes/dispute_cases_api.dart';
import 'package:zangar_control/reviews/reviews_api.dart';
import 'package:zangar_control/shell/control_backends.dart';
import 'package:zangar_control/shell/disputes_support_section.dart';
import 'package:zangar_control/shell/shell_layout.dart';
import 'package:zangar_control/specialists/specialist_requests_api.dart';
import 'package:zangar_control/support/support_sla_api.dart';
import 'package:zangar_control/ui/moderation_screen.dart';
import 'package:zangar_control/ui/reviews_screen.dart';

import 'reviews_test.dart' show FakeReviews;
import 'support/shot.dart';
import 'support_orders_actions_test.dart' show FakeSla, SlaSupport;
import 'ui_test.dart' show FakeApi;
import 'wiring_screens_test.dart' show FakeInsights, FakeRequests;

/// Captures of the phone queue lists (Figma 127:245769, 127:251977, 127:251990, 127:252000, 127:252123) at 390x844.
/// The app bar stands in for the shell's; all names and numbers are made-up fixtures.
const _phone = Size(390, 844);

DateTime _ago(int hours) => DateTime.now().subtract(Duration(hours: hours));

class _Cases implements DisputeCasesApi {
  DisputeCaseRow _row(String id, String order, String reason, String title, String partner, int photos, int hours, int price) => (
    id: id,
    bookingId: 'b$id',
    orderNumber: order,
    serviceTitle: title,
    partnerName: partner,
    specialistName: null,
    reason: reason,
    status: 'open',
    descriptionPreview: title,
    createdAt: _ago(hours),
    resolvedAt: null,
    ageHours: hours,
    messages: 1,
    photos: photos,
    priceType: 'fixed',
    priceFrom: price,
    currency: 'KZT',
  );

  @override
  Future<DisputeCasePage> page({
    String? status,
    String? reason,
    String? partnerId,
    String q = '',
    DateTime? from,
    DateTime? to,
    bool oldestFirst = false,
    int limit = 20,
    int offset = 0,
  }) async {
    final rows = [
      _row('d1', 'Z-101042', 'quality', 'Замена смесителя на кухне', 'СанТехПро', 3, 49, 8000),
      _row('d2', 'Z-101038', 'price', 'Установка розетки', 'Электрик KZ', 1, 26, 12000),
      _row('d3', 'Z-101051', 'no_show', 'Генеральная уборка', 'Чисто Дом', 0, 19, 18000),
    ];
    return (total: rows.length, counts: (open: rows.length, resolved: 13, rejected: 3, cancelled: 1), items: rows);
  }

  @override
  Future<String> exportCsv({String? status, String? reason, String q = '', DateTime? from, DateTime? to}) async => '';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Sla extends FakeSla {
  @override
  Future<SupportQueuePage> queue({
    String? status,
    String? priority,
    String? assignee,
    bool? overdue,
    String query = '',
    int limit = 20,
    int offset = 0,
  }) async {
    SupportQueueItem row(String id, String? order, String category, String pr, String message, int left) => SupportQueueItem(
      id: id,
      category: category,
      priority: pr,
      status: 'open',
      message: message,
      orderNumber: order,
      createdAt: _ago(3),
      dueAt: _ago(1),
      overdue: left < 0,
      minutesLeft: left,
    );
    final items = [
      row('q1', 'Z-100042', 'order', 'high', 'Мастер не приехал в назначенное время', -90),
      row('q2', null, 'payment', 'medium', 'Списали деньги дважды', 40),
      row('q3', 'Z-100071', 'other', 'low', 'Как перенести визит на другой день?', 190),
    ];
    return (total: 3, counts: (open: 7, answered: 4, overdue: 2, unassigned: 2, mine: 1), items: items);
  }
}

ApplicationsApi _applications() => ApplicationsApi(
  baseUrl: 'http://x',
  send: (request) async => http.Response.bytes(
    utf8.encode(
      jsonEncode([
        for (final (id, status, name, form, city, days) in [
          ('a1', 'SUBMITTED', 'ТОО «Дом Мастер»', 'LLP', 'almaty', 3),
          ('a2', 'UNDER_REVIEW', 'ИП Ахметов', 'SOLE_TRADER', 'astana', 1),
          ('a3', 'APPROVED', 'ТОО «СанТехПро»', 'LLP', 'almaty', 20),
        ])
          {
            'id': id,
            'status': status,
            'submittedAt': _ago(days * 24 + 2).toIso8601String(),
            'company': {'officialName': name, 'legalForm': form},
            'profile': {'city': city},
          },
      ]),
    ),
    200,
  ),
);

class _Requests extends FakeRequests {
  @override
  Future<ConnectionRequestPage> requests({RequestStatus? status, String query = '', int limit = 20, int offset = 0}) async {
    final items = [
      if (status == null || status == RequestStatus.newRequest)
        ConnectionRequest(
          id: 'r1',
          specialistId: 's1',
          name: 'Нурлан Б.',
          partnerId: 'p1',
          partnerName: 'СанТехПро',
          city: 'almaty',
          specialtyRu: 'Сантехник',
          status: RequestStatus.newRequest,
          createdAt: _ago(27),
        ),
      if (status == null || status == RequestStatus.inReview)
        ConnectionRequest(
          id: 'r2',
          specialistId: 's2',
          name: 'Айгерим С.',
          partnerId: 'p2',
          partnerName: 'Чисто Дом',
          city: 'astana',
          status: RequestStatus.inReview,
          createdAt: _ago(5),
        ),
    ];
    return (total: items.length, counts: (created: 1, inReview: 1, approved: 7, rejected: 1), items: items);
  }
}

FakeReviews _reviews() => FakeReviews()
  ..items = [
    for (final (id, number, rating, comment, published, hours) in [
      ('v1', 'Z-101055', 1, 'Мастер нагрубил', false, 50),
      ('v2', 'Z-101060', 4, 'Всё сделали, но опоздали на час', false, 22),
      ('v3', 'Z-101002', 5, 'Качественно и быстро', true, 90),
    ])
      ControlReview(
        id: id,
        bookingId: 'b$id',
        orderNumber: number,
        serviceTitle: 'Замена смесителя',
        partnerName: 'СанТехПро',
        rating: rating,
        comment: comment,
        punctual: true,
        quality: false,
        tidy: true,
        published: published,
        createdAt: _ago(hours).toIso8601String(),
      ),
  ];

Widget _framed(String title, Widget body) => ControlBackends(
  reviewInsights: FakeInsights(),
  child: ShellTitle(
    child: Scaffold(
      appBar: AppBar(title: Text(title)),
      body: body,
    ),
  ),
);

Widget _section(int segment) => _framed(
  segment == 0 ? 'Споры' : 'Поддержка',
  DisputesSupportSection(
    disputes: FakeApi([]),
    support: SlaSupport(_Sla()),
    segment: segment,
    onSegment: (_) {},
    onGoHome: () {},
    onGoSettings: () {},
    cases: _Cases(),
  ),
);

Widget _moderation(String title) => _framed(
  title,
  ModerationScreen(applications: _applications(), specialists: _Requests(), reviews: _reviews()),
);

Future<void> _tap(WidgetTester t, String key) async {
  await t.tap(find.byKey(Key(key)).first);
  await t.pumpAndSettle();
}

void main() {
  final shots = <String, (Widget Function(), List<String>)>{
    'disputes': (() => _section(0), []),
    'support': (() => _section(1), []),
    'companies': (() => _moderation('Компании'), []),
    'specialists': (() => _moderation('Специалисты'), ['mod-specialists']),
    'reviews_moderation': (() => _moderation('Отзывы'), ['mod-reviews']),
    'reviews': (() => _framed('Отзывы', ReviewsScreen(api: _reviews())), []),
    'disputes_sheet': (() => _section(0), ['queue-more']),
    'support_sheet': (() => _section(1), ['queue-more']),
    'reviews_sheet': (() => _framed('Отзывы', ReviewsScreen(api: _reviews())), ['queue-more']),
    'companies_sheet': (() => _moderation('Компании'), ['queue-more']),
  };
  for (final entry in shots.entries) {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      final name = '${entry.key}${mode == ThemeMode.dark ? '_dark' : ''}';
      testWidgets('v31 capture $name', skip: !shotsEnabled, (t) async {
        await captureScreen(
          t,
          name,
          entry.value.$1(),
          logical: _phone,
          mode: mode,
          settle: (t) async {
            await t.pumpAndSettle();
            for (final key in entry.value.$2) {
              await _tap(t, key);
            }
          },
        );
      });
    }
  }
}
