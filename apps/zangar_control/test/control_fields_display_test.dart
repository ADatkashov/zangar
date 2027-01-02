import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/analytics/analytics_reports_api.dart';
import 'package:zangar_control/clients/client_directory_api.dart';
import 'package:zangar_control/reviews/reviews_api.dart';
import 'package:zangar_control/settings/platform_settings_api.dart';
import 'package:zangar_control/shell/control_backends.dart';
import 'package:zangar_control/ui/analytics/analytics_retention_tab.dart';
import 'package:zangar_control/ui/client_card/client_card_screen.dart';
import 'package:zangar_control/ui/control_theme.dart';
import 'package:zangar_control/ui/moderation_specialist_view.dart';
import 'package:zangar_control/ui/review_phone_record.dart';
import 'package:zangar_control/ui/settings/notification_settings_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'catalog_test.dart' show FakeCatalog;
import 'support/admin_fakes.dart';
import 'wiring_screens_test.dart' show FakeRequests;

/// The optional fields of the Control reads: city of a client order, company of a client review, specialist of a
/// moderated review, channel note codes and calendar-month cohorts. An older server omits each of them.
Future<void> _pump(WidgetTester t, Widget child, {Size size = const Size(1400, 900), String locale = 'ru'}) async {
  await setView(t, size, locale: locale);
  await t.pumpWidget(
    MaterialApp(
      theme: controlTheme(zangarLightTheme()),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(body: child),
    ),
  );
  await t.pumpAndSettle();
}

class _Reports implements AnalyticsReportsApi {
  _Reports(this.cohort);
  final Map<String, dynamic> cohort;

  @override
  Future<Map<String, dynamic>> retention({DateTime? from, DateTime? to}) async => {
    'cohorts': [
      {
        'cohort': '2026-09',
        'customers': 84,
        'retentionBps': {'30': 4000, '60': 3000, '90': null},
        ...cohort,
      },
    ],
  };

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Settings implements PlatformSettingsApi {
  @override
  Future<Map<String, dynamic>> notifications({String? app, String? category, String? q, int offset = 0, int limit = 20}) async => {
    'channels': [
      {'key': 'push', 'status': 'connected', 'note': 'server push', 'noteCode': 'push_active'},
      {'key': 'sms', 'status': 'not_configured', 'note': 'server sms', 'noteCode': 'something_new'},
      {'key': 'email', 'status': 'not_configured', 'note': 'server email'},
    ],
  };

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Map<String, dynamic> _order([Map<String, dynamic> extra = const {}]) => {
  'id': 'o1',
  'orderNumber': 'Z-1',
  'status': 'completed',
  'serviceTitle': 'Электрик',
  'partnerName': 'Мастер ТОО',
  'slotStart': '2026-12-05T09:00:00Z',
  'createdAt': '2026-12-04T09:00:00Z',
  ...extra,
};

void main() {
  test('city of a client order and company of a client review are read, and may be absent', () {
    expect(parseClientOrder(_order({'city': 'almaty'})).city, 'almaty');
    expect(parseClientOrder(_order()).city, isNull);
    final review = {'id': 'r1', 'orderNumber': 'Z-1', 'rating': 5, 'published': true, 'createdAt': '2026-12-06T10:00:00Z'};
    expect(parseClientReview({...review, 'partnerName': 'Дом Мастер'}).partnerName, 'Дом Мастер');
    expect(parseClientReview(review).partnerName, isNull);
  });

  test('specialist of a review is read from the list and kept by copyWith', () async {
    final api = HttpReviewsApi(
      baseUrl: 'http://x',
      send: (_) async => http.Response('[{"id":"r1","bookingId":"b1","specialistName":"Erlan S."},{"id":"r2","bookingId":"b2"}]', 200),
    );
    final reviews = await api.list();
    expect(reviews.first.specialistName, 'Erlan S.');
    expect(reviews.first.copyWith(published: true).specialistName, 'Erlan S.');
    expect(reviews.last.specialistName, isNull);
  });

  testWidgets('client card: the city name under the order and the company beside a review', (t) async {
    await _pump(
      t,
      ClientCardScreen(
        access: makeAccess(admin: FakeAdmin(), directory: FakeDirectory()),
        subject: 'u1',
        catalog: FakeCatalog(),
        initialTab: ClientCardTab.orders,
      ),
    );
    expect(find.text('Алматы'), findsOneWidget);
    expect(find.text('almaty'), findsNothing);
    await t.tap(find.byKey(const Key('card-tab-reviews')));
    await t.pumpAndSettle();
    expect(find.textContaining(' · Мастер ТОО'), findsOneWidget);
  });

  testWidgets('specialist request rows and record name the city', (t) async {
    await _pump(
      t,
      ControlBackends(
        catalog: FakeCatalog(),
        child: SpecialistModerationView(api: FakeRequests(), tabs: const []),
      ),
      locale: 'en',
    );
    // The fake dictionary names the city in Russian, so the name is told apart from the capitalised slug.
    expect(find.textContaining('Алматы'), findsNWidgets(2));
    expect(find.textContaining('Almaty'), findsNothing);
  });

  testWidgets('one review on a phone names the specialist beside the company (Figma 127:252166)', (t) async {
    const review = ControlReview(
      id: 'r1',
      bookingId: 'b1',
      orderNumber: 'Z-1',
      serviceTitle: 'Установка',
      partnerName: 'СанТехПро',
      specialistName: 'Ерлан С.',
      rating: 1,
      comment: null,
      punctual: true,
      quality: true,
      tidy: true,
      published: false,
      createdAt: '2026-12-28T10:00:00Z',
    );
    await _pump(
      t,
      ReviewPhoneRecord(
        api: HttpReviewsApi(baseUrl: 'http://x', send: (_) async => http.Response('[]', 200)),
        insights: null,
        detail: ControlReviewDetail(review: review, orderStatus: 'completed', slot: DateTime(2026, 12, 27)),
        busy: false,
        onToggle: null,
        onDecided: () {},
      ),
      size: const Size(390, 844),
    );
    expect(find.text('СанТехПро · Ерлан С.'), findsOneWidget);
  });

  testWidgets('channel notes follow the code; an unknown or absent code keeps the server text', (t) async {
    await _pump(t, NotificationSettingsScreen(api: _Settings()));
    expect(find.text('Отправка через Firebase Cloud Messaging работает'), findsOneWidget);
    expect(find.text('server push'), findsNothing);
    expect(find.text('server sms'), findsOneWidget);
    expect(find.text('server email'), findsOneWidget);
  });

  testWidgets('cohorts show calendar months 1-3, a dash until a month is over (Figma 127:251053)', (t) async {
    await _pump(
      t,
      SingleChildScrollView(
        child: AnalyticsRetentionTab(
          api: _Reports({
            'monthBps': {'1': 3100, '2': 2200, '3': null},
          }),
        ),
      ),
    );
    for (final text in ['Месяц 1', 'Месяц 2', 'Месяц 3', '31%', '22%']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.text('40%'), findsNothing);
    expect(find.text('День 30'), findsNothing);
  });

  testWidgets('a server without monthBps keeps the day 30, 60 and 90 columns', (t) async {
    await _pump(t, SingleChildScrollView(child: AnalyticsRetentionTab(api: _Reports(const {}))));
    for (final text in ['День 30', 'День 60', 'День 90', '40%', '30%']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.text('Месяц 1'), findsNothing);
  });
}
