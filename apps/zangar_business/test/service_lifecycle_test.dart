import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/services/services_api.dart';
import 'package:zangar_business/ui/service_details_screen.dart';
import 'package:zangar_business/ui/service_stats_screen.dart';
import 'package:zangar_business/ui/service_status_screen.dart';
import 'package:zangar_business/ui/service_wizard.dart';
import 'package:zangar_business/ui/services_screen.dart';
import 'package:zangar_business/ui/strings.dart';
import 'package:zangar_business/ui/localization/service_lifecycle.dart';
import 'package:zangar_design/zangar_design.dart';

import 'service_fixtures.dart';

Future<void> pumpWidgetUnder(WidgetTester t, Widget home, {String lang = 'ru', Brightness b = Brightness.light, Size size = const Size(400, 900)}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: zangarLightTheme(),
      darkTheme: zangarDarkTheme(),
      themeMode: b == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
      locale: Locale(lang),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: home,
    ),
  );
  await t.pumpAndSettle();
}

ServiceAnalytics analyticsOf({int days = 30, int views = 246, int orders = 12, int? revenue = 96000}) => ServiceAnalytics(
  serviceId: 'o1',
  days: days,
  views: views,
  orders: orders,
  completed: 9,
  cancelled: 1,
  declined: 2,
  revenueTenge: revenue,
  daily: [
    for (var i = 0; i < 7; i++) ServiceDailyPoint(date: '2026-12-0${i + 1}', views: i * 8, orders: i % 2),
  ],
);

Future<void> tapKey(WidgetTester t, String k) async {
  await t.pump(const Duration(seconds: 6)); // let a snack bar leave before tapping below it
  await t.pumpAndSettle();
  if (find.byKey(Key(k)).evaluate().isEmpty) {
    await t.scrollUntilVisible(find.byKey(Key(k)), 200, scrollable: find.byType(Scrollable).first);
  }
  await t.ensureVisible(find.byKey(Key(k)));
  await t.pumpAndSettle();
  await t.tap(find.byKey(Key(k)));
  await t.pumpAndSettle();
}

Future<void> popPage(WidgetTester t) async {
  t.state<NavigatorState>(find.byType(Navigator)).pop();
  await t.pumpAndSettle();
}

/// The list row opens the details; archiving lives on the status screen behind them.
Future<void> openStatus(WidgetTester t) async {
  await tapKey(t, 'service-o1');
  await tapKey(t, 'svc-details-menu-status');
}

void main() {
  test('every lifecycle string exists in RU, KK and EN', () {
    expect(serviceLifecycleKk.keys.toSet(), serviceLifecycleRu.keys.toSet());
    expect(serviceLifecycleEn.keys.toSet(), serviceLifecycleRu.keys.toSet());
  });

  test('HttpServicesApi speaks the lifecycle wire format and parses the new fields', () async {
    final seen = <String>[];
    Map<String, Object?> row({bool archived = false}) => {
      'id': 'o1',
      'title': 'Электрик',
      'summary': 'x',
      'priceFrom': 9500,
      'master': {'name': 'Ерлан'},
      'archived': archived,
      'active': !archived,
      'serviceType': 'both',
      'visitFee': 1000,
      'moderationState': 'pending',
      'addons': [
        {'title': 'Срочно', 'price': 2000},
      ],
    };
    Future<http.Response> send(http.BaseRequest Function() build) async {
      final r = build();
      seen.add('${r.method} ${r.url.path}${r.url.hasQuery ? '?${r.url.query}' : ''} ${r is http.Request ? r.body : ''}');
      if (r.url.path.endsWith('/analytics')) {
        return http.Response(
          jsonEncode({
            'serviceId': 'o1',
            'days': 7,
            'views': 10,
            'orders': 3,
            'completed': 2,
            'cancelled': 1,
            'declined': 0,
            'revenueTenge': 16000,
            'daily': [
              {'date': '2026-12-01', 'views': 4, 'orders': 1},
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (r.url.path.endsWith('/restore')) return http.Response('{"code":"service_archived"}', 409);
      return http.Response(jsonEncode(r.url.path.endsWith('/archive') ? row(archived: true) : row()), 200, headers: {'content-type': 'application/json'});
    }

    final api = HttpServicesApi(baseUrl: 'https://x.test', send: send, companyCity: () async => 'astana');
    final archived = await api.archive('o1');
    expect(archived.archived, isTrue);
    expect(archived.serviceType, ServiceType.both);
    expect(archived.visitFee, 1000);
    expect(archived.awaitsModeration, isTrue);
    expect(archived.addons.single.price, 2000);
    await expectLater(api.restore('o1'), throwsA(isA<ServicesApiException>().having((e) => e.serviceArchived, 'serviceArchived', isTrue)));
    await api.replaceAddons('o1', const [ServiceAddon(title: ' Срочно ', price: 2000)]);
    final a = await api.analytics('o1', days: 7);
    expect(a.views, 10);
    expect(a.revenueTenge, 16000);
    expect(a.daily.single.views, 4);
    await api.create(const OfferInput(title: 't', summary: 's', priceFrom: 1, masterName: 'm', included: [], workStart: '09:00', workEnd: '10:00', slotMinutes: 60, serviceType: ServiceType.office, visitFee: 500));
    expect(seen[0], startsWith('POST /api/v1/partner/services/o1/archive'));
    expect(seen[1], startsWith('POST /api/v1/partner/services/o1/restore'));
    expect(seen[2], 'PUT /api/v1/partner/services/o1/addons {"items":[{"title":"Срочно","price":2000}]}');
    expect(seen[3], startsWith('GET /api/v1/partner/services/o1/analytics?days=7'));
    expect(seen[4], contains('"serviceType":"office"'));
    await api.create(const OfferInput(title: 't', summary: 's', priceFrom: 1, masterName: 'm', included: [], workStart: '09:00', workEnd: '10:00', slotMinutes: 60));
    expect(seen.last, contains('"serviceType":null'));
    expect(seen[4], contains('"visitFee":500'));
  });

  test('old rows without the new fields stay a normal approved home offer', () {
    final o = offer();
    expect(o.archived, isFalse);
    expect(o.serviceType, ServiceType.home);
    expect(o.moderationState, 'approved');
    expect(o.addons, isEmpty);
  });

  testWidgets('list: archive filter, archive from the status screen, restore returns paused', (t) async {
    final api = FakeServices([
      offer(),
      offer(id: 'o2', active: false, title: 'Скрытая'),
      offer(id: 'o3', moderation: 'pending', title: 'Новая'),
      offer(id: 'o4', archived: true, active: false, title: 'Старая'),
    ]);
    await pumpWidgetUnder(t, ServicesScreen(api: api));
    // V3.1 chips carry no counts; «Активные» also lists the offer waiting for moderation (BZ-V3-090).
    expect(find.byKey(const Key('service-o2')), findsNothing);
    expect(t.widget<Text>(find.byKey(const Key('service-pill-o3'))).data, 'на модерации');
    expect(find.byKey(const Key('service-o4')), findsNothing); // archived only under «Архив»

    // archive o1 with a confirmation, from its details and status screen
    await openStatus(t);
    await tapKey(t, 'svc-status-archive');
    expect(find.byKey(const Key('svc-archive-title')), findsOneWidget);
    await t.tap(find.byKey(const Key('svc-archive-cancel')));
    await t.pumpAndSettle();
    expect(api.calls.where((c) => c.startsWith('archive')), isEmpty);
    await tapKey(t, 'svc-status-archive');
    await t.tap(find.byKey(const Key('svc-archive-confirm')));
    await t.pumpAndSettle();
    expect(api.calls, contains('archive:o1'));
    await popPage(t);
    await popPage(t);
    expect(find.byKey(const Key('service-o1')), findsNothing);

    // restore it from the archive: back paused (inactive), not published
    await tapKey(t, 'svc-filter-archive');
    await t.pumpAndSettle();
    expect(find.byKey(const Key('service-o1')), findsOneWidget);
    expect(t.widget<Text>(find.byKey(const Key('service-pill-o1'))).data, 'Архив · клиенты не видят');
    await t.ensureVisible(find.byKey(const Key('service-restore-o1')));
    await t.tap(find.byKey(const Key('service-restore-o1')));
    await t.pumpAndSettle();
    expect(api.calls, contains('restore:o1'));
    expect(api.items.firstWhere((x) => x.id == 'o1').active, isFalse);
    await tapKey(t, 'svc-filter-inactive');
    await t.pumpAndSettle();
    expect(find.byKey(const Key('service-o1')), findsOneWidget);
  });

  testWidgets('details: switching an offer that is archived on the server shows the archived message', (t) async {
    final api = FakeServices([offer()]);
    await pumpWidgetUnder(t, ServicesScreen(api: api));
    api.items = [offer(archived: true, active: false)]; // archived elsewhere after the list loaded
    await tapKey(t, 'service-o1');
    await tapKey(t, 'svc-details-toggle');
    await t.tap(find.byKey(const Key('svc-deactivate-confirm')));
    await t.pumpAndSettle();
    expect(find.text('Услуга в архиве. Восстановите её, чтобы изменить или включить.'), findsOneWidget);
  });

  testWidgets('status: real 30-day views and orders, archive confirm, restore, switch disabled while archived', (t) async {
    final api = FakeServices([offer()])..analyticsData = analyticsOf();
    await pumpWidgetUnder(t, ServiceStatusScreen(api: api, offer: offer(), categoryName: 'Электрика'));
    expect(api.analyticsDays, [30]);
    expect(find.descendant(of: find.byKey(const Key('svc-status-views')), matching: find.text('246')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('svc-status-orders')), matching: find.text('12')), findsOneWidget);
    expect(find.byKey(const Key('svc-status-transitions')), findsNothing); // BZ-V3-099: no source, not shown
    await tapKey(t, 'svc-status-archive');
    await t.tap(find.byKey(const Key('svc-archive-confirm')));
    await t.pumpAndSettle();
    expect(api.calls, contains('archive:o1'));
    expect(find.byKey(const Key('svc-status-restore')), findsOneWidget);
    expect(find.byKey(const Key('svc-status-archive')), findsNothing);
    expect(find.byKey(const Key('svc-status-toggle')), findsNothing); // an archived offer cannot be switched on
    await tapKey(t, 'svc-status-restore');
    expect(api.calls, contains('restore:o1'));
    expect(find.byKey(const Key('svc-status-toggle')), findsOneWidget);
    expect(find.text('Клиенты снова увидят услугу'), findsOneWidget); // paused after restore
  });

  testWidgets('status: analytics failure keeps the honest dashes', (t) async {
    final api = FakeServices([offer()])..analyticsError = const ServicesApiException(500, 'boom');
    await pumpWidgetUnder(t, ServiceStatusScreen(api: api, offer: offer()));
    expect(find.descendant(of: find.byKey(const Key('svc-status-views')), matching: find.text('—')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('stats screen without money shows a dash, not zero', (t) async {
    final api = FakeServices([offer()])..analyticsData = analyticsOf(revenue: null);
    await pumpWidgetUnder(t, ServiceStatsScreen(api: api, offer: offer(), categoryName: 'Электрика'));
    expect(find.descendant(of: find.byKey(const Key('svc-stats-revenue')), matching: find.text('—')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('svc-stats-orders')), matching: find.text('12')), findsOneWidget);
  });

  testWidgets('stats screen: real numbers, 7/30/90 period filter reloads, error retries', (t) async {
    final api = FakeServices([offer()])..analyticsData = analyticsOf();
    await pumpWidgetUnder(t, ServiceStatsScreen(api: api, offer: offer(), categoryName: 'Электрика'));
    expect(find.descendant(of: find.byKey(const Key('svc-stats-views')), matching: find.text('246')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('svc-stats-revenue')), matching: find.text(formatPrice(96000))), findsOneWidget);
    expect(find.byKey(const Key('svc-stats-chart')), findsOneWidget);
    await t.tap(find.byKey(const Key('svc-stats-period-7')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('svc-stats-period-90')));
    await t.pumpAndSettle();
    expect(api.analyticsDays, [30, 7, 90]);
    api.analyticsError = const ServicesApiException(500, 'x');
    await t.tap(find.byKey(const Key('svc-stats-period-30')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('svc-stats-failed')), findsOneWidget);
    api.analyticsError = null;
    await t.tap(find.text('Повторить'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('svc-stats-views')), findsOneWidget);
  });

  testWidgets('stats screen: zero views say so instead of inventing a trend', (t) async {
    final api = FakeServices([offer()])..analyticsData = ServiceAnalytics(serviceId: 'o1', days: 30, views: 0, orders: 0, completed: 0, cancelled: 0, declined: 0, revenueTenge: 0, daily: const []);
    await pumpWidgetUnder(t, ServiceStatsScreen(api: api, offer: offer()));
    expect(find.byKey(const Key('svc-stats-no-views')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  for (final lang in ['ru', 'kk', 'en']) {
    for (final b in [Brightness.light, Brightness.dark]) {
      testWidgets('stats and status lay out at 320 dp / 200% text in $lang $b', (t) async {
        t.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        final api = FakeServices([offer()])..analyticsData = analyticsOf(views: 123456, orders: 98765);
        await pumpWidgetUnder(t, ServiceStatsScreen(api: api, offer: offer(), categoryName: 'Электрика'), lang: lang, b: b, size: const Size(320, 640));
        expect(t.takeException(), isNull);
        await pumpWidgetUnder(t, ServiceStatusScreen(api: api, offer: offer(archived: true, active: false)), lang: lang, b: b, size: const Size(320, 640));
        expect(t.takeException(), isNull);
      });
    }
  }

  testWidgets('details: archived offer shows the archive note and a restore button, no edit', (t) async {
    final api = FakeServices([offer(archived: true, active: false)]);
    await pumpWidgetUnder(t, ServiceDetailsScreen(api: api, offer: offer(archived: true, active: false)));
    expect(find.byKey(const Key('svc-details-restore')), findsOneWidget);
    expect(find.byKey(const Key('svc-details-edit')), findsNothing);
    expect(find.byKey(const Key('svc-details-toggle')), findsNothing);
    await tapKey(t, 'svc-details-restore');
    expect(api.calls, contains('restore:o1'));
    expect(find.byKey(const Key('svc-details-edit')), findsOneWidget);
  });

  testWidgets('details: moderation banner for a pending offer', (t) async {
    final api = FakeServices([offer(moderation: 'pending')]);
    await pumpWidgetUnder(t, ServiceDetailsScreen(api: api, offer: offer(moderation: 'pending')));
    expect(find.text('Услуга проверяется модератором и пока не видна клиентам.'), findsOneWidget);
  });

  testWidgets('wizard: visit fee and add-ons are sent on publish, no service type is chosen; add-ons go through the add-ons endpoint', (t) async {
    final api = FakeServices();
    await pumpWidgetUnder(t, ServiceWizardScreen(api: api));
    await tapKey(t, 'wiz-category-c1');
    await tapKey(t, 'wiz-next');
    await t.enterText(find.byKey(const Key('svc-title')), 'Розетка');
    await t.enterText(find.byKey(const Key('svc-summary')), 'Замена');
    await t.enterText(find.byKey(const Key('svc-master')), 'Айдос');
    expect(find.byKey(const Key('svc-type')), findsNothing); // not on BZ-V3-093
    // V3.1 (BZ-V3-093): add-ons are part of the details step.
    await tapKey(t, 'svc-addon-add');
    await t.enterText(find.byKey(const Key('svc-addon-title')), 'Срочный вызов');
    await t.enterText(find.byKey(const Key('svc-addon-price')), '2000');
    await t.tap(find.byKey(const Key('svc-addon-confirm')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('svc-addon-0')), findsOneWidget);
    await tapKey(t, 'wiz-next');
    await t.enterText(find.byKey(const Key('svc-price')), '3000');
    await tapKey(t, 'svc-visit-check');
    await t.enterText(find.byKey(const Key('svc-visit-fee')), '1000');
    await tapKey(t, 'wiz-next'); // photos
    await tapKey(t, 'wiz-next'); // review
    expect(find.byKey(const Key('wiz-review-type')), findsNothing);
    // V3.1 (BZ-V3-096): the review counts the add-ons.
    expect(find.descendant(of: find.byKey(const Key('wiz-review-extras')), matching: find.text('1')), findsOneWidget);
    await tapKey(t, 'svc-publish');
    expect(api.lastInput!.serviceType, isNull); // the server applies its default
    expect(api.lastInput!.visitFee, 1000);
    expect(api.addonsSaved!.single.title, 'Срочный вызов');
    expect(api.addonsSaved!.single.price, 2000);
  });

  testWidgets('wizard: an invalid visit fee blocks the price step; an add-on without a price is refused', (t) async {
    final api = FakeServices();
    await pumpWidgetUnder(t, ServiceWizardScreen(api: api));
    await tapKey(t, 'wiz-category-c1');
    await tapKey(t, 'wiz-next');
    await t.enterText(find.byKey(const Key('svc-title')), 'Розетка');
    await t.enterText(find.byKey(const Key('svc-summary')), 'Замена');
    await t.enterText(find.byKey(const Key('svc-master')), 'Айдос');
    await tapKey(t, 'svc-addon-add');
    await t.enterText(find.byKey(const Key('svc-addon-title')), 'Опция');
    await t.tap(find.byKey(const Key('svc-addon-confirm')));
    await t.pumpAndSettle();
    expect(find.text('Укажите название и цену от 0'), findsOneWidget);
    await tapKey(t, 'svc-addon-cancel');
    await tapKey(t, 'wiz-next');
    await t.enterText(find.byKey(const Key('svc-price')), '3000');
    await tapKey(t, 'svc-visit-check');
    await t.enterText(find.byKey(const Key('svc-visit-fee')), '999999999999');
    await tapKey(t, 'wiz-next');
    expect(find.text('Укажите сумму от 0 до 100 000 000'), findsOneWidget);
    expect(find.byKey(const Key('svc-visit-fee')), findsOneWidget); // still on the price step
  });

  testWidgets('edit: type, visit fee and add-ons prefill from the server row and save together', (t) async {
    final existing = offer(type: ServiceType.both, visitFee: 700, addons: const [ServiceAddon(title: 'Срочно', price: 1500)]);
    final api = FakeServices([existing]);
    await pumpWidgetUnder(t, ServiceFormScreen(api: api, existing: existing), size: const Size(400, 1800));
    expect(t.widget<TextField>(find.byKey(const Key('svc-visit-fee'))).controller!.text, '700');
    expect(find.byKey(const Key('svc-addon-0')), findsOneWidget);
    await tapKey(t, 'svc-type');
    await t.tap(find.byKey(const Key('svc-type-home')).last);
    await t.pumpAndSettle();
    await tapKey(t, 'svc-addon-remove-0');
    await tapKey(t, 'svc-save');
    expect(api.lastInput!.serviceType, ServiceType.home);
    expect(api.lastInput!.visitFee, 700);
    expect(api.addonsSaved, isEmpty); // the removal is written as an empty replacement
  });

  testWidgets('edit: 409 service_archived explains the archive instead of a generic failure', (t) async {
    final existing = offer(archived: true, active: false);
    final api = FakeServices([existing]);
    await pumpWidgetUnder(t, ServiceFormScreen(api: api, existing: existing), size: const Size(400, 1800));
    await tapKey(t, 'svc-save');
    expect(find.text('Услуга в архиве. Восстановите её, чтобы изменить или включить.'), findsOneWidget);
  });

  testWidgets('RU/KK/EN archive sheet renders', (t) async {
    for (final lang in ['ru', 'kk', 'en']) {
      await t.pumpWidget(const SizedBox()); // a fresh navigator for each language
      final api = FakeServices([offer()]);
      await pumpWidgetUnder(t, ServicesScreen(api: api), lang: lang);
      await openStatus(t);
      await tapKey(t, 'svc-status-archive');
      final ctx = t.element(find.byKey(const Key('svc-archive-title')));
      expect(find.text(Strings.of(ctx)['svcArchiveTitle']), findsOneWidget);
      await t.tap(find.byKey(const Key('svc-archive-cancel')));
      await t.pumpAndSettle();
    }
  });
}
