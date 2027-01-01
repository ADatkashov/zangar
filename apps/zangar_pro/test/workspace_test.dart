import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_pro/app.dart' show proDarkTheme, proLightTheme;
import 'package:zangar_pro/jobs/models.dart';
import 'package:kunde_maps_sdk/kunde_maps_sdk.dart';
import 'package:zangar_pro/ui/availability_screen.dart';
import 'package:zangar_pro/ui/dashboard_screen.dart';
import 'package:zangar_pro/ui/job_map_screen.dart';
import 'package:zangar_pro/ui/disputes_screen.dart';
import 'package:zangar_pro/ui/jobs_screen.dart';
import 'package:zangar_pro/ui/reviews_screen.dart';
import 'package:zangar_pro/ui/schedule_screen.dart';
import 'package:zangar_pro/ui/support_screen.dart';

import 'support/fake_jobs.dart' show FakeApi, job;

Future<void> pumpScreen(
  WidgetTester t,
  FakeApi api,
  Widget screen, {
  Size size = const Size(400, 800),
}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.localesTestValue = [const Locale('ru')];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  await t.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      theme: proLightTheme(),
      darkTheme: proDarkTheme(),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      localeResolutionCallback: (l, supported) => supported.firstWhere(
        (s) => s.languageCode == l?.languageCode,
        orElse: () => const Locale('ru'),
      ),
      home: screen,
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  testWidgets('availability: unavailable home block, settings screen saves only on Сохранить', (t) async {
    final api = FakeApi([]);
    await pumpScreen(t, api, DashboardScreen(api: api));
    await t.tap(find.byKey(const Key('availability-switch')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('dashboard-unavailable')), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('become-available')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('become-available')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('dashboard-unavailable')), findsNothing);
    api.calls.clear();
    await t.tap(find.byKey(const Key('availability-open')));
    await t.pumpAndSettle();
    expect(find.byType(AvailabilityScreen), findsOneWidget);
    await t.tap(find.byKey(const Key('availability-screen-switch')));
    await t.pumpAndSettle();
    expect(api.calls, isEmpty); // local until saved
    await t.ensureVisible(find.byKey(const Key('availability-save')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('availability-save')));
    await t.pumpAndSettle();
    expect(api.calls, contains('availability:false'));
    expect(find.byType(AvailabilityScreen), findsNothing);
    expect(find.byKey(const Key('dashboard-unavailable')), findsOneWidget);
  });

  testWidgets(
    'dashboard: current job, next job and availability toggle hits the server',
    (t) async {
      final now = CityTime.now();
      final api = FakeApi([
        job(
          JobStatus.assigned,
          id: 'today-new',
          slot: DateTime(now.year, now.month, now.day, 14),
        ),
        job(
          JobStatus.inProgress,
          id: 'today-work',
          slot: DateTime(now.year, now.month, now.day, 10),
        ),
        job(
          JobStatus.completed,
          id: 'today-done',
          slot: DateTime(now.year, now.month, now.day, 9),
        ),
      ]);
      api.feedData = const Feed(unread: 1, items: []);
      await pumpScreen(t, api, DashboardScreen(api: api));
      // A job in work is the screen's subject; the new assignment waits in the orders.
      expect(find.byKey(const Key('today-job-card')), findsOneWidget);
      expect(find.byKey(const Key('new-job-banner')), findsNothing);
      await t.scrollUntilVisible(find.byKey(const Key('next-job-card')), 120);
      expect(find.byKey(const Key('next-job-card')), findsOneWidget);
      await t.tap(find.byKey(const Key('availability-switch')));
      await t.pumpAndSettle();
      expect(api.calls, contains('availability:false'));
      // Off the line the job under way stays, with its action; the notice and the way back appear.
      expect(find.byKey(const Key('dashboard-unavailable')), findsOneWidget);
      expect(find.byKey(const Key('today-job-card')), findsOneWidget);
      expect(find.byKey(const Key('slide-action')), findsOneWidget);
    },
  );

  testWidgets('dashboard auto-refresh: the interval reloads silently, data stays visible', (t) async {
    final now = CityTime.now();
    final api = FakeApi([job(JobStatus.assigned, id: 'fresh', slot: DateTime(now.year, now.month, now.day, 14))]);
    // pumpScreen settles with pumpAndSettle, which cannot be used with a periodic timer: host manually.
    t.view.physicalSize = const Size(400, 800) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    t.platformDispatcher.localesTestValue = [const Locale('ru')];
    addTearDown(t.platformDispatcher.clearLocalesTestValue);
    await t.pumpWidget(MaterialApp(
      theme: zangarLightTheme(),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: DashboardScreen(api: api, autoRefreshInterval: const Duration(seconds: 5)),
    ));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.pump();
    expect(api.listCalls, 1);
    expect(find.byKey(const Key('availability-card')), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
    await t.pump();
    await t.pump();
    expect(api.listCalls, 2, reason: 'the timer fired exactly one silent reload');
    expect(find.byKey(const Key('availability-card')), findsOneWidget, reason: 'no skeleton flash during silent reload');
    await t.pumpWidget(const SizedBox());
    await t.pump();
  });

  testWidgets('jobs auto-refresh: the interval reloads without clearing the list', (t) async {
    final api = FakeApi([job(JobStatus.assigned, id: 'j1')]);
    t.view.physicalSize = const Size(400, 800) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    t.platformDispatcher.localesTestValue = [const Locale('ru')];
    addTearDown(t.platformDispatcher.clearLocalesTestValue);
    await t.pumpWidget(MaterialApp(
      theme: zangarLightTheme(),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: JobsScreen(api: api, autoRefreshInterval: const Duration(seconds: 5)),
    ));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.pump();
    expect(api.listCalls, 1);
    await t.pump(const Duration(seconds: 5));
    await t.pump();
    await t.pump();
    expect(api.listCalls, 2);
    await t.pumpWidget(const SizedBox());
    await t.pump();
  });

  testWidgets(
    'dashboard: unlinked shows waiting state, deactivated shows its own state',
    (t) async {
      final unlinked = FakeApi([])
        ..meError = const JobsApiException(403, 'not_a_specialist');
      await pumpScreen(t, unlinked, DashboardScreen(api: unlinked));
      expect(find.byKey(const Key('account-waiting')), findsOneWidget);
      expect(find.text('Ожидание подключения'), findsOneWidget);

      final deactivated = FakeApi([])
        ..meError = const JobsApiException(403, 'specialist_deactivated');
      await pumpScreen(t, deactivated, DashboardScreen(api: deactivated));
      expect(find.byKey(const Key('account-deactivated')), findsOneWidget);
      expect(find.text('Ваш аккаунт деактивирован компанией'), findsOneWidget);

      // ref 8: restricted is its own full state with a working support CTA and retry
      final restricted = FakeApi([])
        ..meError = const JobsApiException(403, 'account_restricted');
      await pumpScreen(t, restricted, DashboardScreen(api: restricted));
      expect(find.byKey(const Key('account-restricted')), findsOneWidget);
      expect(find.text('Доступ к аккаунту ограничен'), findsOneWidget);
      expect(find.text('Что делать?'), findsOneWidget);
      expect(find.textContaining('проверкой данных'), findsOneWidget);
      await t.ensureVisible(find.byKey(const Key('account-restricted-support')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('account-restricted-support')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('support-empty')), findsOneWidget);
      await t.tap(find.byType(BackButton));
      await t.pumpAndSettle();
      restricted.meError = null;
      await t.scrollUntilVisible(find.byKey(const Key('account-restricted-retry')), 120);
      await t.tap(find.byKey(const Key('account-restricted-retry')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('account-restricted')), findsNothing);

      // the jobs tab shows the same state instead of a generic load error
      final restrictedJobs = FakeApi([])
        ..listError = const JobsApiException(403, 'account_restricted');
      await pumpScreen(t, restrictedJobs, JobsScreen(api: restrictedJobs));
      expect(find.byKey(const Key('account-restricted')), findsOneWidget);
    },
  );

  testWidgets('orders filter narrows by search text', (t) async {
    final api = FakeApi([
      job(JobStatus.assigned, id: 'mixer', title: 'Ремонт смесителя'),
      job(JobStatus.assigned, id: 'socket', title: 'Замена розетки'),
    ]);
    await pumpScreen(t, api, JobsScreen(api: api));
    expect(find.byKey(const Key('job-mixer')), findsOneWidget);
    await t.tap(find.byKey(const Key('jobs-filter')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('filter-query')), 'смесител');
    for (var i = 0; i < 6; i++) {
      if (find.byKey(const Key('filter-apply')).evaluate().isNotEmpty) break;
      await t.drag(find.byType(ListView).first, const Offset(0, -250));
      await t.pumpAndSettle();
    }
    await t.ensureVisible(find.byKey(const Key('filter-apply')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('filter-apply')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('job-mixer')), findsOneWidget);
    expect(find.byKey(const Key('job-socket')), findsNothing);

    // The status chips narrow further (ref 20): cancelled-only hides both assigned jobs.
    await t.tap(find.byKey(const Key('jobs-filter')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('filter-status-cancelled')));
    await t.pumpAndSettle();
    for (var i = 0; i < 6; i++) {
      if (find.byKey(const Key('filter-apply')).evaluate().isNotEmpty) break;
      await t.drag(find.byType(ListView).first, const Offset(0, -250));
      await t.pumpAndSettle();
    }
    await t.ensureVisible(find.byKey(const Key('filter-apply')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('filter-apply')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('job-mixer')), findsNothing);
    expect(find.byKey(const Key('jobs-empty')), findsOneWidget);
  });

  testWidgets('orders filter sort by time puts the earliest slot first', (
    t,
  ) async {
    final now = CityTime.now();
    DateTime at(int h) => DateTime(now.year, now.month, now.day, h);
    final api = FakeApi([
      job(JobStatus.completed, id: 'done', slot: at(8)),
      job(JobStatus.assigned, id: 'new', slot: at(20)),
    ]);
    await pumpScreen(t, api, JobsScreen(api: api));
    // Default (server) order: the assigned job ranks before the completed one.
    final newY = t.getTopLeft(find.byKey(const Key('job-new'))).dy;
    final doneY = t.getTopLeft(find.byKey(const Key('job-done'))).dy;
    expect(newY, lessThan(doneY));

    await t.tap(find.byKey(const Key('jobs-filter')));
    await t.pumpAndSettle();
    for (var i = 0; i < 6; i++) {
      if (find.byKey(const Key('filter-sort-time')).evaluate().isNotEmpty) break;
      await t.drag(find.byType(ListView).first, const Offset(0, -250));
      await t.pumpAndSettle();
    }
    await t.ensureVisible(find.byKey(const Key('filter-sort-time')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('filter-sort-time')));
    await t.pumpAndSettle();
    for (var i = 0; i < 6; i++) {
      if (find.byKey(const Key('filter-apply')).evaluate().isNotEmpty) break;
      await t.drag(find.byType(ListView).first, const Offset(0, -250));
      await t.pumpAndSettle();
    }
    await t.ensureVisible(find.byKey(const Key('filter-apply')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('filter-apply')));
    await t.pumpAndSettle();
    final newY2 = t.getTopLeft(find.byKey(const Key('job-new'))).dy;
    final doneY2 = t.getTopLeft(find.byKey(const Key('job-done'))).dy;
    expect(doneY2, lessThan(newY2));
  });

  testWidgets(
    'schedule day view lists the day, its week row opens it, company hours are behind the notice',
    (t) async {
      final now = CityTime.now();
      final api = FakeApi([
        job(
          JobStatus.assigned,
          id: 's1',
          slot: DateTime(now.year, now.month, now.day, 11),
        ),
      ]);
      api.scheduleData.add(const ProScheduleDay(weekday: 1, start: '09:00', end: '18:00'));
      await pumpScreen(t, api, ScheduleScreen(api: api));
      expect(find.byKey(const Key('schedule-job-s1')), findsOneWidget);
      expect(find.byKey(const Key('work-schedule-note')), findsNothing);
      expect(find.byType(Switch), findsNothing);
      await t.tap(find.byKey(const Key('schedule-mode-week')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('schedule-job-s1')), findsNothing);
      expect(find.byType(Switch), findsNothing);
      await t.tap(find.byKey(Key('schedule-day-${now.day}-${now.month}')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('schedule-job-s1')), findsOneWidget);
      await t.ensureVisible(find.byKey(const Key('open-work-schedule')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('open-work-schedule')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('work-schedule-note')), findsOneWidget);
    },
  );

  testWidgets(
    'schedule month view: tapping a day with a job lists it',
    (t) async {
      final now = CityTime.now();
      final api = FakeApi([
        job(
          JobStatus.assigned,
          id: 'm1',
          slot: DateTime(now.year, now.month, now.day, 11),
        ),
      ]);
      await pumpScreen(t, api, ScheduleScreen(api: api));
      await t.tap(find.byKey(const Key('schedule-mode-month')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('month-range')), findsOneWidget);
      await t.ensureVisible(
        find.byKey(Key('schedule-month-day-${now.day}-${now.month}')),
      );
      await t.pumpAndSettle();
      await t.tap(
        find.byKey(Key('schedule-month-day-${now.day}-${now.month}')),
      );
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.byKey(const Key('schedule-job-m1')), 150);
      expect(find.byKey(const Key('schedule-job-m1')), findsOneWidget);
    },
  );

  testWidgets('history searches the own orders by number, narrows by status and filters', (t) async {
    final now = CityTime.now();
    final api = FakeApi([
      job(JobStatus.assigned, id: 'h1', orderNumber: 'Z-100201', slot: DateTime(now.year, now.month, now.day, 11)),
      job(JobStatus.completed, id: 'h2', orderNumber: 'Z-100202', slot: DateTime(now.year, now.month, now.day - 3, 9)),
    ]);
    await pumpScreen(t, api, ScheduleScreen(api: api));
    await t.ensureVisible(find.byKey(const Key('schedule-history')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('schedule-history')));
    await t.pumpAndSettle();
    final open = find.byKey(const Key('history-job-h1'));
    final done = find.byKey(const Key('history-job-h2'));
    expect((open.evaluate().length, done.evaluate().length), (1, 1));
    await t.enterText(find.byType(TextField), '100202');
    await t.pumpAndSettle();
    expect((open.evaluate().length, done.evaluate().length), (0, 1));
    await t.enterText(find.byType(TextField), '');
    await t.tap(find.byKey(const Key('history-status-active')));
    await t.pumpAndSettle();
    expect((open.evaluate().length, done.evaluate().length), (1, 0));
    await t.tap(find.byKey(const Key('history-status-all')));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Фильтр'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('filter-period-today')));
    await t.tap(find.byKey(const Key('filter-apply')));
    await t.pumpAndSettle();
    expect((open.evaluate().length, done.evaluate().length), (1, 0));
  });

  testWidgets(
    'job map: with a customer point it renders a map, without one it says so honestly',
    (t) async {
      final withPoint = Job(
        id: 'jm1',
        status: JobStatus.accepted,
        serviceTitle: 'Ремонт смесителя',
        slot: DateTime(2026, 12, 15, 10),
        street: 'Абая 10',
        apartment: '25',
        version: 2,
        latitude: 43.24,
        longitude: 76.89,
      );
      // The native MapLibre view never settles in a widget test (style/tile
      // loading keeps scheduling frames), so pump a bounded number of frames
      // instead of pumpAndSettle and assert the SDK widget is in the tree.
      await t.pumpWidget(
        MaterialApp(
          theme: zangarLightTheme(),
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
          home: JobMapScreen(
            job: withPoint,
            onDirections: () {},
            routeLoader: (_, _) async => throw StateError('GPS unavailable'),
          ),
        ),
      );
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byType(KundeMapView), findsOneWidget);
      expect(find.byKey(const Key('route-start')), findsOneWidget);
      // External map next to the in-app one; the route button stays the pinned one.
      expect(find.byKey(const Key('map-show')), findsOneWidget);
      expect(find.byKey(const Key('map-route')), findsNothing);
      // No device position / routing: the chip and the route row are hidden, never faked.
      expect(find.byKey(const Key('route-distance-chip')), findsNothing);
      expect(find.byKey(const Key('route-row')), findsNothing);

      final withoutPoint = Job(
        id: 'jm2',
        status: JobStatus.accepted,
        serviceTitle: 'Ремонт смесителя',
        slot: DateTime(2026, 12, 15, 10),
        street: 'Абая 10',
        apartment: '25',
        version: 1,
      );
      await pumpScreen(
        t,
        FakeApi([]),
        JobMapScreen(job: withoutPoint, onDirections: () {}),
      );
      expect(find.byKey(const Key('job-map-nopoint')), findsOneWidget);
      expect(find.byType(KundeMapView), findsNothing);
    },
  );

  testWidgets('history searches the own orders by number, narrows by status and filters', (t) async {
    final now = CityTime.now();
    final api = FakeApi([
      job(JobStatus.assigned, id: 'h1', orderNumber: 'Z-100201', slot: DateTime(now.year, now.month, now.day, 11)),
      job(JobStatus.completed, id: 'h2', orderNumber: 'Z-100202', slot: DateTime(now.year, now.month, now.day - 3, 9)),
    ]);
    await pumpScreen(t, api, ScheduleScreen(api: api));
    await t.ensureVisible(find.byKey(const Key('schedule-history')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('schedule-history')));
    await t.pumpAndSettle();
    final open = find.byKey(const Key('history-job-h1'));
    final done = find.byKey(const Key('history-job-h2'));
    expect((open.evaluate().length, done.evaluate().length), (1, 1));
    await t.enterText(find.byType(TextField), '100202');
    await t.pumpAndSettle();
    expect((open.evaluate().length, done.evaluate().length), (0, 1));
    await t.enterText(find.byType(TextField), '');
    await t.tap(find.byKey(const Key('history-status-active')));
    await t.pumpAndSettle();
    expect((open.evaluate().length, done.evaluate().length), (1, 0));
    await t.tap(find.byKey(const Key('history-status-all')));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Фильтр'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('filter-period-today')));
    await t.tap(find.byKey(const Key('filter-apply')));
    await t.pumpAndSettle();
    expect((open.evaluate().length, done.evaluate().length), (1, 0));
  });

  testWidgets(
    'job map: real route shows the distance chip and copy-address; layout holds at 320dp / 200% in RU, KK and EN',
    (t) async {
      final leg = RouteLeg(
        origin: const GeoPoint(43.23, 76.88),
        route: MapRoute({
          'distance_m': 4700,
          'duration_s': 900,
          'steps': <Object>[],
          'geometry': {
            'coordinates': [
              [76.88, 43.23],
              [76.89, 43.24],
            ],
          },
        }),
      );
      final j = Job(
        id: 'jm3',
        status: JobStatus.inProgress,
        serviceTitle: 'Ремонт смесителя',
        slot: DateTime(2026, 12, 15, 10),
        street: 'ул. Абая, 102',
        apartment: 'кв. 34',
        note: 'Протекает смеситель на кухне, нужен ремонт или замена.',
        version: 1,
        latitude: 43.24,
        longitude: 76.89,
        orderNumber: '12458',
      );
      var directions = 0;
      for (final lang in ['ru', 'kk', 'en']) {
        t.view.physicalSize = const Size(320, 640);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        await t.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            theme: zangarLightTheme(),
            locale: Locale(lang),
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
            builder: (c, w) => MediaQuery(
              data: MediaQuery.of(c).copyWith(textScaler: const TextScaler.linear(2)),
              child: w!,
            ),
            home: JobMapScreen(
              job: j,
              onDirections: () => directions++,
              routeLoader: (_, _) async => leg,
              mapBuilder: (c, center, dark, language, ready) =>
                  const ColoredBox(color: Color(0xFFEEEEEE)),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: lang);
        expect(find.byKey(const Key('route-distance-chip')), findsOneWidget);
        expect(find.byKey(const Key('route-copy-address')), findsOneWidget);
        expect(find.byKey(const Key('route-comment')), findsOneWidget);
        expect(find.byKey(const Key('route-order-title')), findsOneWidget);
      }
      await t.ensureVisible(find.byKey(const Key('route-start')));
      await t.tap(find.byKey(const Key('route-start')));
      expect(directions, 1);
    },
  );

  testWidgets('reviews: empty state, then a review with rating and criteria', (
    t,
  ) async {
    final api = FakeApi([]);
    await pumpScreen(t, api, ReviewsScreen(api: api));
    expect(find.byKey(const Key('reviews-empty')), findsOneWidget);

    api.reviewsData.add(
      ProReview(
        id: 'r1',
        bookingId: 'b1',
        orderNumber: 'Z-1001',
        serviceTitle: 'Ремонт смесителя',
        rating: 5,
        comment: 'Отлично',
        quality: true,
        published: false,
        createdAt: DateTime(2026, 12, 8, 10),
      ),
    );
    await pumpScreen(t, api, ReviewsScreen(api: api));
    expect(find.byKey(const Key('review-r1')), findsOneWidget);
    await t.tap(find.byKey(const Key('review-r1')));
    await t.pumpAndSettle();
    expect(find.text('«Отлично»'), findsOneWidget);
    expect(find.textContaining('Качество'), findsOneWidget);
  });

  testWidgets(
    'dispute detail: own thread post goes to the server with a client id',
    (t) async {
      final api = FakeApi([]);
      api.disputesData.add(
        ProDispute(
          id: 'd1',
          bookingId: 'b1',
          orderNumber: 'Z-1002',
          serviceTitle: 'Ремонт смесителя',
          slot: DateTime(2026, 12, 7, 9),
          reason: 'quality',
          description: 'Не устраивает качество',
          status: 'open',
          createdAt: DateTime(2026, 12, 8, 10),
        ),
      );
      await pumpScreen(t, api, DisputesScreen(api: api));
      await t.tap(find.byKey(const Key('dispute-d1')));
      await t.pumpAndSettle();
      // The order card shows the booked slot the API sends (ref 65).
      expect(find.byKey(const Key('dispute-slot')), findsOneWidget);
      for (var i = 0; i < 6; i++) {
        if (find.byKey(const Key('thread-input')).evaluate().isNotEmpty) break;
        await t.drag(find.byType(ListView).first, const Offset(0, -250));
        await t.pumpAndSettle();
      }
      await t.enterText(
        find.byKey(const Key('thread-input')),
        'Приеду и исправлю',
      );
      await t.tap(find.byKey(const Key('thread-send')));
      await t.pumpAndSettle();
      expect(api.calls, contains('dispute-msg:d1'));
      expect(find.text('Приеду и исправлю'), findsOneWidget);
    },
  );

  testWidgets('support: create a request and see it in the list', (t) async {
    final api = FakeApi([]);
    await pumpScreen(t, api, SupportScreen(api: api));
    expect(find.byKey(const Key('support-empty')), findsOneWidget);
    await t.tap(find.byKey(const Key('support-new')));
    await t.pumpAndSettle();
    await t.enterText(
      find.byKey(const Key('support-message')),
      'Не открывается заказ',
    );
    await t.tap(find.byKey(const Key('support-send')));
    await t.pumpAndSettle();
    expect(api.calls, contains('support-create:order'));
    expect(find.text('Не открывается заказ'), findsOneWidget);
  });

  testWidgets('support: sending again after a lost answer keeps the request id', (t) async {
    final api = FakeApi([])..loseSupportAnswer = true;
    await pumpScreen(t, api, SupportScreen(api: api));
    await t.tap(find.byKey(const Key('support-new')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('support-message')), 'Не открывается заказ');
    await t.tap(find.byKey(const Key('support-send')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('support-send')));
    await t.pumpAndSettle();
    expect(api.supportIds, hasLength(2));
    expect(api.supportIds.toSet(), hasLength(1));
  });
}
