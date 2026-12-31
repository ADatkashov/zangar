import 'package:flutter_test/flutter_test.dart';
import 'package:kunde_maps_sdk/kunde_maps_sdk.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_design/zangar_design.dart' show CityTime, Feed, FeedItem;
import 'package:zangar_pro/ui/availability_screen.dart';
import 'package:zangar_pro/ui/notifications_screen.dart';
import 'package:zangar_pro/ui/job_map_screen.dart';
import 'package:zangar_pro/ui/job_screen.dart';
import 'package:zangar_pro/ui/job_gone_view.dart';
import 'package:zangar_pro/ui/job_decline_screen.dart';

import 'shot.dart';
import 'fake_jobs.dart' as ui show FakeApi, job;

import 'package:zangar_pro/shell/splash.dart';

import 'capture_fixtures.dart';

/// Neutral stand-in for the native map (the real MapLibre view cannot render
/// in a headless test). Used only by design captures.
class _FakeMapPainter extends CustomPainter {
  _FakeMapPainter({this.dark = false});
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = Color(dark ? 0xFF1B2127 : 0xFFF1EFE8),
    );
    final road = Paint()
      ..color = dark ? const Color(0xFF2A323A) : Colors.white
      ..strokeWidth = 5;
    for (var x = 0.0; x < size.width; x += 46) {
      canvas.drawLine(Offset(x, 0), Offset(x + 20, size.height), road);
    }
    for (var y = 0.0; y < size.height; y += 40) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y + 12), road);
    }
  }

  @override
  bool shouldRepaint(_) => false;
}

void registerShellCaptures() {
  final job = Job(
    id: 'j',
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
  testWidgets('capture pro ref 27 route', skip: !shotsEnabled, (t) async {
    final route = MapRoute({
      'distance_m': 4700,
      'duration_s': 900,
      'steps': <Object>[],
      'geometry': {
        'coordinates': [
          [76.88, 43.23],
          [76.89, 43.24],
        ],
      },
    });
    await captureScreen(
      t,
      'pro27',
      JobMapScreen(
        job: job,
        onDirections: () {},
        routeLoader: (d, l) async =>
            RouteLeg(origin: const GeoPoint(43.23, 76.88), route: route),
        mapBuilder: (c, center, dark, lang, ready) =>
            CustomPaint(painter: _FakeMapPainter(dark: dark)),
      ),
    );
  });

  testWidgets('capture pro 1 splash', skip: !shotsEnabled, (t) async {
    await captureScreen(
      t,
      'pro01',
      const SplashScreen(),
      logical: const Size(450, 800), // reference aspect 9:16
      settle: (t) => t.pump(const Duration(milliseconds: 300)),
    );
  });

  testWidgets('capture pro 1 splash dark', skip: !shotsEnabled, (t) async {
    await captureScreen(
      t,
      'pro01-dark',
      const SplashScreen(),
      logical: const Size(450, 800),
      mode: ThemeMode.dark,
      settle: (t) => t.pump(const Duration(milliseconds: 300)),
    );
  });

  testWidgets('capture pro 10 home', skip: !shotsEnabled, (t) async {
    final now = CityTime.now();
    final api = ui.FakeApi([
      ui.job(
        JobStatus.assigned,
        id: 'a',
        slot: DateTime(now.year, now.month, now.day, 14),
        slotEnd: DateTime(now.year, now.month, now.day, 16),
        title: 'Ремонт смесителя',
        orderNumber: 'Z-10458',
        customerName: 'Айнур М.',
      ),
      ui.job(
        JobStatus.assigned,
        id: 'b',
        slot: DateTime(now.year, now.month, now.day, 15),
        slotEnd: DateTime(now.year, now.month, now.day, 17),
        orderNumber: 'Z-10459',
        customerName: 'Ерлан К.',
      ),
      ui.job(
        JobStatus.assigned,
        id: 'c',
        slot: DateTime(now.year, now.month, now.day, 17),
        slotEnd: DateTime(now.year, now.month, now.day, 19),
        orderNumber: 'Z-10460',
        customerName: 'Динара С.',
      ),
      ui.job(
        JobStatus.inProgress,
        id: 'd',
        slot: DateTime(now.year, now.month, now.day, 16),
        slotEnd: DateTime(now.year, now.month, now.day, 18),
        orderNumber: 'Z-10457',
        customerName: 'Айгерім Н.',
      ),
      ui.job(
        JobStatus.completed,
        id: 'e',
        slot: DateTime(now.year, now.month, now.day, 8),
        slotEnd: DateTime(now.year, now.month, now.day, 10),
        orderNumber: 'Z-10451',
        customerName: 'Сергей И.',
      ),
      ui.job(
        JobStatus.completed,
        id: 'f',
        slot: DateTime(now.year, now.month, now.day, 7),
        slotEnd: DateTime(now.year, now.month, now.day, 9),
        orderNumber: 'Z-10449',
        customerName: 'Алия А.',
      ),
    ]);
    await captureScreen(t, 'pro10', shell(api), logical: const Size(450, 800));
    await captureScreen(t, 'pro10_dark', shell(api), logical: const Size(450, 800), mode: ThemeMode.dark);
    await captureScreen(
      t,
      'pro10_320',
      shell(api),
      logical: const Size(320, 640),
      textScale: 2,
      locale: const Locale('kk'),
    );
  });

  testWidgets('capture accepted job', skip: !shotsEnabled, (t) async {
    final now = CityTime.now();
    final accepted = ui.job(
      JobStatus.accepted,
      slot: DateTime(now.year, now.month, now.day, 14),
      slotEnd: DateTime(now.year, now.month, now.day, 15),
      orderNumber: 'Z-100042',
      customerName: 'Алия Н.',
      note: 'Течёт под раковиной, перекрыли воду. Нужно сегодня.',
    );
    Widget screen() => JobScreen(job: accepted, api: ui.FakeApi([accepted]));
    await captureScreen(t, 'v31_job_accepted', screen(), logical: const Size(390, 844));
    await captureScreen(t, 'v31_job_accepted_dark', screen(), logical: const Size(390, 844), mode: ThemeMode.dark);
    await captureScreen(t, 'v31_job_accepted_320', screen(), logical: const Size(320, 640), textScale: 2, locale: const Locale('kk'));
  });

  testWidgets('capture assigned job and decline', skip: !shotsEnabled, (t) async {
    final now = CityTime.now();
    final assigned = ui.job(
      JobStatus.assigned,
      slot: DateTime(now.year, now.month, now.day, 14),
      slotEnd: DateTime(now.year, now.month, now.day, 15),
      orderNumber: 'Z-100042',
      customerName: 'Алия Н.',
      note: 'Течёт под раковиной, перекрыли воду. Нужно сегодня.',
    );
    final cancelled = ui.job(
      JobStatus.cancelled,
      slot: DateTime(now.year, now.month, now.day, 14),
      orderNumber: 'Z-100042',
      customerName: 'Алия Н.',
    );
    final api = ui.FakeApi([assigned]);
    for (final (name, screen) in [
      ('v31_job_assigned', () => JobScreen(job: assigned, api: api) as Widget),
      ('v31_job_decline', () => JobDeclineScreen(api: api, job: assigned) as Widget),
      ('v31_job_cancelled', () => JobScreen(job: cancelled, api: ui.FakeApi([cancelled])) as Widget),
      ('v31_job_gone', () => const JobGoneView() as Widget),
    ]) {
      await captureScreen(t, name, screen(), logical: const Size(390, 844));
      await captureScreen(t, '${name}_dark', screen(), logical: const Size(390, 844), mode: ThemeMode.dark);
      await captureScreen(t, '${name}_320', screen(), logical: const Size(320, 640), textScale: 2, locale: const Locale('kk'));
    }
  });

  testWidgets('capture tabs', skip: !shotsEnabled, (t) async {
    final api = tripApi();
    await captureScreen(
      t,
      'pro16',
      shell(api),
      settle: (t) async {
        await t.pumpAndSettle();
        await tab(t, 'tab-orders');
      },
    );
    await captureScreen(
      t,
      'pro56',
      shell(api),
      settle: (t) async {
        await t.pumpAndSettle();
        await tab(t, 'tab-schedule');
      },
    );
    Future<void> toProfile(WidgetTester t) async {
      await t.pumpAndSettle();
      await tab(t, 'tab-profile');
    }

    final profileApi = tripApi();
    profileApi.meData = const ProMe(
      name: 'Тестовый мастер',
      partnerName: 'Тестовая компания',
      available: true,
      ratingAvg: 4.9,
      publishedReviews: 128,
      totalReviews: 140,
      completedJobs: 128,
      specialtyRu: 'Мастер по сантехнике',
      specialtyKk: 'Сантехник шебері',
      specialtyEn: 'Plumbing specialist',
      verified: true,
      experienceYears: 7,
    );
    await captureScreen(t, 'pro66', shell(profileApi), settle: toProfile);
    await captureScreen(
      t,
      'pro66_dark',
      shell(profileApi),
      mode: ThemeMode.dark,
      settle: toProfile,
    );
    await captureScreen(
      t,
      'pro66_320',
      shell(profileApi),
      logical: const Size(320, 640),
      textScale: 2,
      locale: const Locale('kk'),
      settle: toProfile,
    );
  });

  testWidgets('capture orders segments', skip: !shotsEnabled, (t) async {
    final now = CityTime.now();
    DateTime at(int h, [int d = 0]) =>
        DateTime(now.year, now.month, now.day + d, h);
    final api = ui.FakeApi([
      ui.job(
        JobStatus.assigned,
        id: 'a',
        slot: at(14),
        title: 'Ремонт смесителя',
        orderNumber: 'Z-10501',
        customerName: 'Иван П.',
      ),
      ui.job(
        JobStatus.assigned,
        id: 'b',
        slot: at(16),
        title: 'Замена розетки',
        orderNumber: 'Z-10502',
        customerName: 'Айгерим Н.',
      ),
      ui.job(
        JobStatus.assigned,
        id: 'c',
        slot: at(10, 1),
        title: 'Подключение стиральной машины',
        orderNumber: 'Z-10503',
        customerName: 'Алексей С.',
      ),
      ui.job(
        JobStatus.enRoute,
        id: 'd',
        slot: at(10),
        title: 'Ремонт стиральной машины',
        orderNumber: 'Z-10504',
        customerName: 'Айдар Н.',
      ),
      ui.job(
        JobStatus.arrived,
        id: 'e',
        slot: at(12),
        title: 'Установка смесителя',
        orderNumber: 'Z-10505',
        customerName: 'Динара С.',
      ),
      ui.job(
        JobStatus.inProgress,
        id: 'f',
        slot: at(14),
        title: 'Ремонт электропроводки',
        orderNumber: 'Z-10506',
        customerName: 'Ерлан К.',
      ),
      ui.job(
        JobStatus.completed,
        id: 'g',
        slot: at(8, -1),
        title: 'Ремонт смесителя',
        orderNumber: 'Z-10507',
        customerName: 'Айбек Н.',
      ),
      ui.job(
        JobStatus.cancelled,
        id: 'h',
        slot: at(9, -2),
        title: 'Установка бойлера',
        orderNumber: 'Z-10508',
        customerName: 'Самат И.',
      ),
    ]);
    for (final (name, seg) in [
      ('pro17', 'seg-fresh'),
      ('pro18', 'seg-active'),
      ('pro19', 'seg-history'),
    ]) {
      Future<void> go(WidgetTester t) => selectOrderSegment(t, seg);

      await captureScreen(t, name, shell(api), settle: go);
      await captureScreen(
        t,
        '${name}_dark',
        shell(api),
        mode: ThemeMode.dark,
        settle: go,
      );
      await captureScreen(
        t,
        '${name}_320',
        shell(api),
        logical: const Size(320, 640),
        textScale: 2,
        locale: const Locale('kk'),
        settle: go,
      );
    }
  });

  /// light 512x768 + dark + 320dp/200% kk (the audit's required samples per group).
  testWidgets('capture home states', skip: !shotsEnabled, (t) async {
    final now = CityTime.now();
    DateTime at(int h) => DateTime(now.year, now.month, now.day, h);
    ui.FakeApi one() => ui.FakeApi([
      ui.job(
        JobStatus.assigned,
        id: 'a',
        slot: at(14),
        title: 'Ремонт сантехники',
      ),
    ]);
    await trio(t, 'pro14', () {
      final a = one();
      a.feedData = const Feed(unread: 1, items: []);
      return shell(a);
    });
    ui.FakeApi off() {
      final a = ui.FakeApi([]);
      a.setAvailability(false);
      return a;
    }

    await trio(t, 'pro13', () => shell(off()));
    await trio(
      t,
      'pro12',
      () => AvailabilityScreen(api: ui.FakeApi([]), initialAvailable: true),
    );
  });

  testWidgets('capture schedule', skip: !shotsEnabled, (t) async {
    final now = CityTime.now();
    DateTime at(int h, int m, [int d = 0]) =>
        DateTime(now.year, now.month, now.day + d, h, m);
    ui.FakeApi data() {
      final api = ui.FakeApi([
        ui.job(
          JobStatus.inProgress,
          id: 's1',
          slot: at(9, 0),
          slotEnd: at(10, 30),
          title: 'Ремонт смесителя',
          orderNumber: 'Z-100147',
        ),
        ui.job(
          JobStatus.accepted,
          id: 's2',
          slot: at(13, 0),
          slotEnd: at(15, 0),
          title: 'Установка розетки',
          orderNumber: 'Z-100148',
        ),
        ui.job(
          JobStatus.accepted,
          id: 's3',
          slot: at(16, 30),
          slotEnd: at(18, 0),
          title: 'Ремонт унитаза',
          orderNumber: 'Z-100149',
        ),
        ui.job(
          JobStatus.accepted,
          id: 's4',
          slot: at(11, 0, 2),
          slotEnd: at(12, 0, 2),
          title: 'Проверка отопления',
          orderNumber: 'Z-100150',
        ),
        ui.job(
          JobStatus.completed,
          id: 's5',
          slot: at(10, 0, -3),
          slotEnd: at(11, 0, -3),
          title: 'Замена крана',
          orderNumber: 'Z-100140',
        ),
      ]);
      api.scheduleData.addAll([
        for (var d = 1; d <= 5; d++)
          ProScheduleDay(weekday: d, start: '09:00', end: '18:00'),
      ]);
      return api;
    }

    // Native ref aspects: day 738x1600, week/month 800x1600.
    for (final (name, mode, size) in [
      ('pro57', 'schedule-mode-day', const Size(369, 800)),
      ('pro58', 'schedule-mode-week', const Size(400, 800)),
      ('pro56', 'schedule-mode-month', const Size(400, 800)),
    ]) {
      Future<void> go(WidgetTester t) async {
        await t.pumpAndSettle();
        await tab(t, 'tab-schedule');
        if (mode == 'schedule-mode-day') return; // the default view
        for (final dy in [-150.0, 300.0, -450.0]) {
          if (find.byKey(Key(mode)).evaluate().isNotEmpty) break;
          await t.drag(find.byType(Scrollable).first, Offset(0, dy));
          await t.pumpAndSettle();
        }
        await t.ensureVisible(find.byKey(Key(mode)));
        await t.pumpAndSettle();
        await t.tap(find.byKey(Key(mode)));
        await t.pumpAndSettle();
        // the reference frames start at the top of the page
        await t.drag(find.byType(Scrollable).first, const Offset(0, 600));
        await t.pumpAndSettle();
      }

      await captureScreen(t, name, shell(data()), logical: size, settle: go);
      await captureScreen(
        t,
        '${name}_dark',
        shell(data()),
        logical: size,
        mode: ThemeMode.dark,
        settle: go,
      );
      await captureScreen(
        t,
        '${name}_320',
        shell(data()),
        logical: const Size(320, 640),
        textScale: 2,
        locale: const Locale('kk'),
        settle: go,
      );
    }
  });

  testWidgets('capture notifications', skip: !shotsEnabled, (t) async {
    final now = CityTime.now();
    FeedItem item(
      int id,
      String action,
      String title,
      DateTime at, {
      bool read = false,
      String? orderNumber,
      String? street,
      String? apartment,
      String? detail,
    }) => FeedItem(
      id: id,
      bookingId: 'b$id',
      serviceTitle: title,
      action: action,
      status: 'x',
      at: at,
      read: read,
      orderNumber: orderNumber,
      street: street,
      apartment: apartment,
      detail: detail,
    );
    DateTime at(int d, int h, int m) =>
        DateTime(now.year, now.month, now.day - d, h, m);
    final feed = Feed(
      unread: 2,
      items: [
        item(
          1,
          'assign',
          'Ремонт сантехники',
          at(0, 14, 32),
          orderNumber: 'Z-100245',
          street: 'Алматы, ул. Абая',
          apartment: '150',
        ),
        item(
          2,
          'reschedule',
          'Установка розетки',
          at(0, 12, 18),
          orderNumber: 'Z-100238',
          detail: DateTime(
            now.year,
            now.month,
            now.day + 1,
            14,
          ).toIso8601String(),
        ),
        item(3, 'accept', 'Замена смесителя', at(0, 10, 0), read: true),
        item(
          4,
          'complete',
          'Прочистка канализации',
          at(1, 18, 47),
          read: true,
          orderNumber: 'Z-100221',
        ),
        item(5, 'review', 'Ремонт унитаза', at(1, 11, 6), read: true),
      ],
    );
    await trio(
      t,
      'pro15',
      () =>
          ProNotificationsScreen(load: () async => feed, markRead: () async {}),
    );
    await trio(
      t,
      'pro84',
      () => ProNotificationsScreen(
        load: () async => const Feed(unread: 0, items: []),
        markRead: () async {},
      ),
    );
  });

  testWidgets('capture linked success and map 6 26', skip: !shotsEnabled, (
    t,
  ) async {
    final waiting = tripApi()
      ..meError = const JobsApiException(403, 'not_a_specialist')
      ..acceptClearsError = true;
    await captureScreen(
      t,
      'pro06',
      shell(waiting),
      logical: const Size(450, 800),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.ensureVisible(find.byKey(const Key('account-waiting-accept')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('account-waiting-accept')));
        await t.pumpAndSettle();
      },
    );
    final route = MapRoute({
      'distance_m': 4700,
      'duration_s': 960,
      'steps': <Object>[],
      'geometry': {
        'coordinates': [
          [76.88, 43.23],
          [76.89, 43.24],
        ],
      },
    });
    final mapJob = Job(
      id: 'j',
      status: JobStatus.inProgress,
      serviceTitle: 'Ремонт смесителя',
      slot: DateTime(2026, 12, 15, 14),
      slotEnd: DateTime(2026, 12, 15, 16),
      street: 'Алматы, ул. Абая, 150',
      apartment: 'кв. 45',
      note: 'Протекает смеситель на кухне, нужен ремонт или замена.',
      version: 1,
      latitude: 43.24,
      longitude: 76.89,
      orderNumber: '12458',
      customerName: 'Айнур М.',
    );
    await captureScreen(
      t,
      'pro26',
      JobMapScreen(
        job: mapJob,
        onDirections: () {},
        onCall: () {},
        routeLoader: (d, l) async =>
            RouteLeg(origin: const GeoPoint(43.23, 76.88), route: route),
        mapBuilder: (c, center, dark, lang, ready) =>
            CustomPaint(painter: _FakeMapPainter(dark: dark)),
      ),
    );
  });
}
