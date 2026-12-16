import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kunde_maps_sdk/kunde_maps_sdk.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_pro/auth/pro_auth.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/jobs/photo_io.dart';
import 'package:zangar_pro/ui/photos_section.dart';
import 'package:zangar_pro/ui/sign_in_screen.dart';
import 'package:zangar_pro/ui/job_screen.dart';
import 'package:zangar_pro/ui/estimate_editor_screen.dart';
import 'package:zangar_pro/ui/estimate_line_screen.dart';
import 'package:zangar_pro/ui/reviews_screen.dart';
import 'package:zangar_pro/ui/disputes_screen.dart';
import 'package:zangar_pro/ui/support_screen.dart';
import 'package:zangar_design/zangar_design.dart' show Feed, FeedItem;
import 'package:zangar_pro/ui/availability_screen.dart';
import 'package:zangar_pro/ui/notifications_screen.dart';
import 'package:zangar_pro/ui/job_map_screen.dart';

import 'support/shot.dart';
import 'ui_test.dart' as ui show FakeApi, job;
import 'package:zangar_pro/shell/app_settings.dart';
import 'package:zangar_pro/shell/pro_shell.dart';
import 'package:zangar_pro/shell/splash.dart';

/// Neutral stand-in for the native map (the real MapLibre view cannot render
/// in a headless test). Used only by design captures.
class _FakeMapPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFF1EFE8));
    final road = Paint()..color = Colors.white..strokeWidth = 5;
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

class _FakeBrowser implements AuthBrowser {
  @override
  Future<Uri?> authorize(Uri url, String scheme) async => null;
}

/// Picker stand-in for the photo-flow captures: always returns the same tiny
/// PNG, so the preview dialog (ref 49) renders without a platform picker.
class _FakePicker implements PhotoPicker {
  _FakePicker(this.bytes);

  final Uint8List bytes;

  @override
  Future<PickedPhoto?> pick(PhotoSource source) async =>
      PickedPhoto(bytes, 'image/png');
}

/// Uploader stand-in: gated (ref 50, stays uploading) or failing (ref 51).
class _FakeUploader implements PhotoUploader {
  _FakeUploader({this.gate, this.fail = false});

  final Completer<void>? gate;
  final bool fail;

  @override
  Future<void> put(
    String url,
    Uint8List bytes,
    String contentType,
    void Function(double) onProgress,
  ) async {
    if (fail) throw const PhotoUploadException(0);
    await gate?.future;
    onProgress(1);
  }
}

void main() {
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
            CustomPaint(painter: _FakeMapPainter()),
      ),
    );
  });

  ProShell shell(ui.FakeApi api) => ProShell(api: api, settings: AppSettings(), onSignOut: () {});

  testWidgets('capture pro 1 splash', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'pro01', const SplashScreen(), settle: (t) => t.pump(const Duration(milliseconds: 300)));
  });

  testWidgets('capture pro 10 home', skip: !shotsEnabled, (t) async {
    final now = DateTime.now();
    final api = ui.FakeApi([
      ui.job(JobStatus.assigned, id: 'a', slot: DateTime(now.year, now.month, now.day, 14), slotEnd: DateTime(now.year, now.month, now.day, 16), title: 'Ремонт смесителя', orderNumber: 'Z-10458', customerName: 'Айнур М.'),
      ui.job(JobStatus.assigned, id: 'b', slot: DateTime(now.year, now.month, now.day, 15), slotEnd: DateTime(now.year, now.month, now.day, 17), orderNumber: 'Z-10459', customerName: 'Ерлан К.'),
      ui.job(JobStatus.assigned, id: 'c', slot: DateTime(now.year, now.month, now.day, 17), slotEnd: DateTime(now.year, now.month, now.day, 19), orderNumber: 'Z-10460', customerName: 'Динара С.'),
      ui.job(JobStatus.inProgress, id: 'd', slot: DateTime(now.year, now.month, now.day, 16), slotEnd: DateTime(now.year, now.month, now.day, 18), orderNumber: 'Z-10457', customerName: 'Айгерім Н.'),
      ui.job(JobStatus.completed, id: 'e', slot: DateTime(now.year, now.month, now.day, 8), slotEnd: DateTime(now.year, now.month, now.day, 10), orderNumber: 'Z-10451', customerName: 'Сергей И.'),
      ui.job(JobStatus.completed, id: 'f', slot: DateTime(now.year, now.month, now.day, 7), slotEnd: DateTime(now.year, now.month, now.day, 9), orderNumber: 'Z-10449', customerName: 'Алия А.'),
    ]);
    await captureScreen(t, 'pro10', shell(api));
    await captureScreen(t, 'pro10_dark', shell(api), mode: ThemeMode.dark);
    await captureScreen(t, 'pro10_320', shell(api), logical: const Size(320, 640), textScale: 2, locale: const Locale('kk'));
  });

  ui.FakeApi tripApi() {
    final now = DateTime.now();
    DateTime at(int h) => DateTime(now.year, now.month, now.day, h);
    return ui.FakeApi([
      ui.job(JobStatus.assigned, id: 'a', slot: at(14), title: 'Ремонт смесителя', orderNumber: 'Z-10458', customerName: 'Айнур М.'),
      ui.job(JobStatus.inProgress, id: 'b', slot: at(10), slotEnd: at(12), title: 'Ремонт стиральной машины', orderNumber: 'Z-10453', customerName: 'Алия А.'),
      ui.job(JobStatus.enRoute, id: 'c', slot: at(16), title: 'Прочистка канализации', orderNumber: 'Z-10447', customerName: 'Ерлан К.'),
      ui.job(JobStatus.completed, id: 'd', slot: at(8), title: 'Замена розетки', orderNumber: 'Z-10432', customerName: 'Динара Н.'),
    ]);
  }

  Future<void> tab(WidgetTester t, String key) async {
    await t.tap(find.byKey(Key(key)));
    await t.pumpAndSettle();
  }

  testWidgets('capture tabs', skip: !shotsEnabled, (t) async {
    final api = tripApi();
    await captureScreen(t, 'pro16', shell(api), settle: (t) async {
      await t.pumpAndSettle();
      await tab(t, 'tab-orders');
    });
    await captureScreen(t, 'pro56', shell(api), settle: (t) async {
      await t.pumpAndSettle();
      await tab(t, 'tab-schedule');
    });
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
    await captureScreen(t, 'pro66_dark', shell(profileApi), mode: ThemeMode.dark, settle: toProfile);
    await captureScreen(t, 'pro66_320', shell(profileApi), logical: const Size(320, 640), textScale: 2, locale: const Locale('kk'), settle: toProfile);
  });

  testWidgets('capture orders segments', skip: !shotsEnabled, (t) async {
    final now = DateTime.now();
    DateTime at(int h, [int d = 0]) => DateTime(now.year, now.month, now.day + d, h);
    final api = ui.FakeApi([
      ui.job(JobStatus.assigned, id: 'a', slot: at(14), title: 'Ремонт смесителя', orderNumber: 'Z-10501', customerName: 'Иван П.'),
      ui.job(JobStatus.assigned, id: 'b', slot: at(16), title: 'Замена розетки', orderNumber: 'Z-10502', customerName: 'Айгерим Н.'),
      ui.job(JobStatus.assigned, id: 'c', slot: at(10, 1), title: 'Подключение стиральной машины', orderNumber: 'Z-10503', customerName: 'Алексей С.'),
      ui.job(JobStatus.enRoute, id: 'd', slot: at(10), title: 'Ремонт стиральной машины', orderNumber: 'Z-10504', customerName: 'Айдар Н.'),
      ui.job(JobStatus.arrived, id: 'e', slot: at(12), title: 'Установка смесителя', orderNumber: 'Z-10505', customerName: 'Динара С.'),
      ui.job(JobStatus.inProgress, id: 'f', slot: at(14), title: 'Ремонт электропроводки', orderNumber: 'Z-10506', customerName: 'Ерлан К.'),
      ui.job(JobStatus.completed, id: 'g', slot: at(8, -1), title: 'Ремонт смесителя', orderNumber: 'Z-10507', customerName: 'Айбек Н.'),
      ui.job(JobStatus.cancelled, id: 'h', slot: at(9, -2), title: 'Установка бойлера', orderNumber: 'Z-10508', customerName: 'Самат И.'),
    ]);
    for (final (name, seg) in [('pro17', 'seg-fresh'), ('pro18', 'seg-active'), ('pro19', 'seg-history')]) {
      Future<void> go(WidgetTester t) async {
        await t.pumpAndSettle();
        await tab(t, 'tab-orders');
        if (t.view.physicalSize.width < 700) {
          await t.ensureVisible(find.byKey(Key(seg)));
          await t.pumpAndSettle();
        }
        await t.tap(find.byKey(Key(seg)));
        await t.pumpAndSettle();
      }
      await captureScreen(t, name, shell(api), settle: go);
      await captureScreen(t, '${name}_dark', shell(api), mode: ThemeMode.dark, settle: go);
      await captureScreen(t, '${name}_320', shell(api), logical: const Size(320, 640), textScale: 2, locale: const Locale('kk'), settle: go);
    }
  });

  /// light 512x768 + dark + 320dp/200% kk (the audit's required samples per group).
  Future<void> trio(WidgetTester t, String name, Widget Function() w) async {
    await captureScreen(t, name, w());
    await captureScreen(t, '${name}_dark', w(), mode: ThemeMode.dark);
    await captureScreen(t, '${name}_320', w(), logical: const Size(320, 640), textScale: 2, locale: const Locale('kk'));
  }

  testWidgets('capture home states', skip: !shotsEnabled, (t) async {
    final now = DateTime.now();
    DateTime at(int h) => DateTime(now.year, now.month, now.day, h);
    ui.FakeApi one() => ui.FakeApi([ui.job(JobStatus.assigned, id: 'a', slot: at(14), title: 'Ремонт сантехники')]);
    await trio(t, 'pro14', () => shell(one()));
    ui.FakeApi off() {
      final a = ui.FakeApi([]);
      a.setAvailability(false);
      return a;
    }
    await trio(t, 'pro13', () => shell(off()));
    await trio(t, 'pro12', () => AvailabilityScreen(api: ui.FakeApi([]), initialAvailable: true));
  });

  testWidgets('capture schedule', skip: !shotsEnabled, (t) async {
    final now = DateTime.now();
    DateTime at(int h, int m, [int d = 0]) => DateTime(now.year, now.month, now.day + d, h, m);
    ui.FakeApi data() {
      final api = ui.FakeApi([
        ui.job(JobStatus.inProgress, id: 's1', slot: at(9, 0), slotEnd: at(10, 30), title: 'Ремонт смесителя', orderNumber: 'Z-100147'),
        ui.job(JobStatus.accepted, id: 's2', slot: at(13, 0), slotEnd: at(15, 0), title: 'Установка розетки', orderNumber: 'Z-100148'),
        ui.job(JobStatus.accepted, id: 's3', slot: at(16, 30), slotEnd: at(18, 0), title: 'Ремонт унитаза', orderNumber: 'Z-100149'),
        ui.job(JobStatus.accepted, id: 's4', slot: at(11, 0, 2), slotEnd: at(12, 0, 2), title: 'Проверка отопления', orderNumber: 'Z-100150'),
        ui.job(JobStatus.completed, id: 's5', slot: at(10, 0, -3), slotEnd: at(11, 0, -3), title: 'Замена крана', orderNumber: 'Z-100140'),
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
      }
      await captureScreen(t, name, shell(data()), logical: size, settle: go);
      await captureScreen(t, '${name}_dark', shell(data()), logical: size, mode: ThemeMode.dark, settle: go);
      await captureScreen(t, '${name}_320', shell(data()), logical: const Size(320, 640), textScale: 2, locale: const Locale('kk'), settle: go);
    }
  });

  testWidgets('capture notifications', skip: !shotsEnabled, (t) async {
    final now = DateTime.now();
    FeedItem item(int id, String action, String title, DateTime at, {bool read = false, String? orderNumber, String? street, String? apartment, String? detail}) =>
        FeedItem(id: id, bookingId: 'b$id', serviceTitle: title, action: action, status: 'x', at: at, read: read, orderNumber: orderNumber, street: street, apartment: apartment, detail: detail);
    DateTime at(int d, int h, int m) => DateTime(now.year, now.month, now.day - d, h, m);
    final feed = Feed(unread: 2, items: [
      item(1, 'assign', 'Ремонт сантехники', at(0, 14, 32), orderNumber: 'Z-100245', street: 'Алматы, ул. Абая', apartment: '150'),
      item(2, 'reschedule', 'Установка розетки', at(0, 12, 18), orderNumber: 'Z-100238', detail: DateTime(now.year, now.month, now.day + 1, 14).toIso8601String()),
      item(3, 'accept', 'Замена смесителя', at(0, 10, 0), read: true),
      item(4, 'complete', 'Прочистка канализации', at(1, 18, 47), read: true, orderNumber: 'Z-100221'),
      item(5, 'review', 'Ремонт унитаза', at(1, 11, 6), read: true),
    ]);
    await trio(t, 'pro15', () => ProNotificationsScreen(load: () async => feed, markRead: () async {}));
    await trio(t, 'pro84', () => ProNotificationsScreen(load: () async => const Feed(unread: 0, items: []), markRead: () async {}));
  });

  testWidgets('capture job screens', skip: !shotsEnabled, (t) async {
    final api = tripApi();
    Job rich(JobStatus st, {String? cancelReasonCategory}) => Job(
      id: 'r',
      status: st,
      serviceTitle: 'Установка смесителя',
      slot: DateTime(2026, 12, 14, 14),
      slotEnd: DateTime(2026, 12, 14, 16),
      startedAt: DateTime.now().subtract(const Duration(minutes: 12, seconds: 34)),
      acceptedAt: DateTime(2026, 12, 14, 10, 24),
      enRouteAt: DateTime(2026, 12, 14, 11, 10),
      arrivedAt: DateTime(2026, 12, 14, 11, 32),
      street: 'Алматы, ул. Абая, 150',
      apartment: 'кв. 45',
      note: 'Демонтаж старого смесителя, установка нового смесителя, проверка герметичности.',
      version: 1,
      orderNumber: '4587',
      customerName: 'Айнур М.',
      materialsNeeded: true,
      latitude: 43.24,
      longitude: 76.89,
      cancelReasonCategory: cancelReasonCategory,
    );
    await trio(t, 'pro24', () => JobScreen(job: rich(JobStatus.accepted), api: api));
    await trio(t, 'pro21', () => JobScreen(job: rich(JobStatus.assigned), api: api));
    await trio(t, 'pro29', () => JobScreen(job: rich(JobStatus.enRoute), api: api));
    await trio(t, 'pro31', () => JobScreen(job: rich(JobStatus.arrived), api: api));
    await trio(t, 'pro33', () => JobScreen(job: rich(JobStatus.inProgress), api: api));
    await trio(
      t,
      'pro25',
      () => JobScreen(
        job: rich(JobStatus.cancelled, cancelReasonCategory: 'changed_plans'),
        api: api,
      ),
    );
    await api.propose(
      'r',
      kind: EstimateKind.estimate,
      title: 'Замена и подключение смесителя',
      amountTenge: 39400,
      lines: const [
        EstimateLine(kind: EstimateLineKind.service, title: 'Замена смесителя', qty: 1, unit: 'услуга', unitPriceTenge: 12000),
        EstimateLine(kind: EstimateLineKind.material, title: 'Смеситель для кухни', qty: 1, unit: 'шт', unitPriceTenge: 24900),
        EstimateLine(kind: EstimateLineKind.material, title: 'Расходные материалы', qty: 1, unit: 'компл.', unitPriceTenge: 2500),
      ],
    );
    await captureScreen(
      t,
      'pro43',
      JobScreen(job: rich(JobStatus.arrived), api: api),
      settle: (t) async {
        await t.pumpAndSettle();
        for (var i = 0; i < 12; i++) {
          final f = find.byKey(const Key('estimate-banner-e1'));
          if (f.evaluate().isNotEmpty) {
            final dy = t.getCenter(f).dy;
            if (dy >= 0 && dy < 500) break;
          }
          await t.drag(find.byType(ListView).first, const Offset(0, -250));
          await t.pumpAndSettle();
        }
      },
    );
    Future<void> toBanner(String key) async {
      await t.pumpAndSettle();
      for (var i = 0; i < 12; i++) {
        final f = find.byKey(Key(key));
        if (f.evaluate().isNotEmpty) {
          final dy = t.getCenter(f).dy;
          if (dy >= 0 && dy < 500) break;
        }
        await t.drag(find.byType(ListView).first, const Offset(0, -250));
        await t.pumpAndSettle();
      }
    }

    final api44 = tripApi();
    api44.estimates_.add(
      const Estimate(
        id: 'e44',
        kind: EstimateKind.estimate,
        title: 'Замена и подключение смесителя',
        amountTenge: 36200,
        status: EstimateStatus.approved,
        lines: [
          EstimateLine(kind: EstimateLineKind.service, title: 'Замена смесителя', qty: 1, unit: 'услуга', unitPriceTenge: 8000),
          EstimateLine(kind: EstimateLineKind.service, title: 'Демонтаж старого смесителя', qty: 1, unit: 'услуга', unitPriceTenge: 3000),
          EstimateLine(kind: EstimateLineKind.material, title: 'Смеситель (кухонный)', qty: 1, unit: 'шт', unitPriceTenge: 24000),
          EstimateLine(kind: EstimateLineKind.material, title: 'Уплотнительная лента', qty: 1, unit: 'шт', unitPriceTenge: 1200),
        ],
      ),
    );
    await captureScreen(
      t,
      'pro44',
      JobScreen(job: rich(JobStatus.arrived), api: api44),
      settle: (_) => toBanner('estimate-banner-e44'),
      logical: const Size(450, 800),
    );
    final api45 = tripApi();
    api45.estimates_.add(
      const Estimate(
        id: 'e45',
        kind: EstimateKind.estimate,
        title: 'Замена и подключение смесителя',
        amountTenge: 45800,
        status: EstimateStatus.rejected,
        lines: [
          EstimateLine(kind: EstimateLineKind.service, title: 'Установка смесителя', qty: 1, unit: 'шт', unitPriceTenge: 8000),
          EstimateLine(kind: EstimateLineKind.material, title: 'Смеситель (стандарт)', qty: 1, unit: 'шт', unitPriceTenge: 28000),
        ],
      ),
    );
    await captureScreen(
      t,
      'pro45',
      JobScreen(job: rich(JobStatus.arrived), api: api45),
      settle: (_) => toBanner('estimate-banner-e45'),
      logical: const Size(400, 800),
    );
    Future<void> openFromJob(String triggerKey) async {
      await t.pumpAndSettle();
      for (var i = 0; i < 10; i++) {
        if (find.byKey(Key(triggerKey)).evaluate().isNotEmpty) break;
        await t.drag(find.byType(ListView).first, const Offset(0, -250));
        await t.pumpAndSettle();
      }
      await t.ensureVisible(find.byKey(Key(triggerKey)));
      await t.pumpAndSettle();
      await t.tap(find.byKey(Key(triggerKey)));
      await t.pumpAndSettle();
    }

    await captureScreen(
      t,
      'pro35',
      JobScreen(job: rich(JobStatus.arrived), api: tripApi()),
      settle: (_) => openFromJob('job-problem-report'),
    );
    await captureScreen(
      t,
      'pro36',
      JobScreen(job: rich(JobStatus.accepted), api: tripApi()),
      settle: (_) => openFromJob('job-reschedule-request'),
    );
    await captureScreen(t, 'pro38', EstimateEditorScreen(api: api, jobId: 'a', initialTitle: 'Ремонт смесителя на кухне', orderNumber: 'ZP-01458'));
  });

  testWidgets('capture review and dispute details 62 65', skip: !shotsEnabled, (t) async {
    final api = tripApi();
    api.reviewsData.add(
      ProReview(
        id: 'rv1',
        bookingId: 'b1',
        orderNumber: 'Z-100147',
        serviceTitle: 'Ремонт смесителя',
        rating: 5,
        comment: 'Отличная работа! Мастер приехал вовремя, быстро нашёл причину протечки и аккуратно заменил смеситель. Всё работает, никаких проблем.',
        punctual: true,
        quality: true,
        tidy: true,
        published: true,
        createdAt: DateTime(2026, 12, 11, 16, 45),
      ),
    );
    await captureScreen(
      t,
      'pro62',
      ReviewsScreen(api: api),
      logical: const Size(369, 800),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('review-rv1')));
        await t.pumpAndSettle();
      },
    );
    api.disputesData.add(
      ProDispute(
        id: 'dp1',
        bookingId: 'b1',
        orderNumber: 'Z-100147',
        serviceTitle: 'Ремонт смесителя',
        reason: 'quality',
        description: 'Клиент считает, что проблема не решена — смеситель всё ещё подтекает.',
        status: 'open',
        createdAt: DateTime(2026, 12, 10, 14, 26),
      ),
    );
    await captureScreen(
      t,
      'pro65',
      DisputesScreen(api: api),
      logical: const Size(369, 800),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('dispute-dp1')));
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture filter and client 20 34', skip: !shotsEnabled, (t) async {
    final api = tripApi();
    await captureScreen(
      t,
      'pro20',
      shell(api),
      settle: (t) async {
        await t.pumpAndSettle();
        await tab(t, 'tab-orders');
        await t.tap(find.byKey(const Key('jobs-filter')));
        await t.pumpAndSettle();
      },
    );
    final clientJob = Job(
      id: 'r',
      status: JobStatus.accepted,
      serviceTitle: 'Установка смесителя',
      slot: DateTime(2026, 12, 14, 14),
      slotEnd: DateTime(2026, 12, 14, 16),
      startedAt: DateTime.now().subtract(const Duration(minutes: 12, seconds: 34)),
      acceptedAt: DateTime(2026, 12, 14, 10, 24),
      enRouteAt: DateTime(2026, 12, 14, 11, 10),
      arrivedAt: DateTime(2026, 12, 14, 11, 32),
      street: 'Алматы, ул. Абая, 150',
      apartment: 'кв. 45',
      note: 'Демонтаж старого смесителя, установка нового смесителя, проверка герметичности.',
      version: 1,
      orderNumber: '4587',
      customerName: 'Айнур М.',
      materialsNeeded: true,
      latitude: 43.24,
      longitude: 76.89,
    );
    await captureScreen(
      t,
      'pro34',
      JobScreen(job: clientJob, api: api),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('job-customer-card')));
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture lists', skip: !shotsEnabled, (t) async {
    final api = tripApi();
    api.meData = const ProMe(
      name: 'Тестовый мастер',
      partnerName: 'Тестовая компания',
      available: true,
      ratingAvg: 4.7,
      publishedReviews: 3,
      totalReviews: 3,
      completedJobs: 214,
    );
    api.reviewsData.addAll([
      ProReview(
        id: 'rv61a',
        bookingId: 'b61a',
        orderNumber: 'Z-100147',
        serviceTitle: 'Ремонт смесителя',
        rating: 5,
        comment: 'Отличная работа! Быстро и аккуратно заменил смеситель. Всё работает, спасибо!',
        published: true,
        createdAt: DateTime(2026, 12, 10, 12, 0),
      ),
      ProReview(
        id: 'rv61b',
        bookingId: 'b61b',
        orderNumber: 'Z-100138',
        serviceTitle: 'Установка розетки',
        rating: 4,
        comment: 'Качественно установил розетку, всё аккуратно. Приехал вовремя, вежливый мастер.',
        published: true,
        createdAt: DateTime(2026, 12, 8, 12, 0),
      ),
      ProReview(
        id: 'rv61c',
        bookingId: 'b61c',
        orderNumber: 'Z-100132',
        serviceTitle: 'Ремонт унитаза',
        rating: 5,
        comment: 'Починил унитаз, теперь всё отлично. Рекомендую!',
        published: true,
        createdAt: DateTime(2026, 12, 6, 12, 0),
      ),
    ]);
    await captureScreen(
      t,
      'pro61',
      ReviewsScreen(api: api),
      logical: const Size(369, 800),
    );
    final disputesApi = tripApi();
    disputesApi.disputesData.addAll([
      ProDispute(
        id: 'dp64a',
        bookingId: 'b64a',
        orderNumber: 'Z-100132',
        serviceTitle: 'Ремонт смесителя',
        reason: 'volume',
        description: 'Клиент не согласен с объёмом работ',
        status: 'open',
        createdAt: DateTime(2025, 1, 22, 14, 20),
      ),
      ProDispute(
        id: 'dp64b',
        bookingId: 'b64b',
        orderNumber: 'Z-100118',
        serviceTitle: 'Замена смесителя',
        reason: 'price',
        description: 'Вопрос по стоимости материалов',
        status: 'resolved',
        createdAt: DateTime(2025, 1, 18, 10, 5),
      ),
      ProDispute(
        id: 'dp64c',
        bookingId: 'b64c',
        orderNumber: 'Z-100104',
        serviceTitle: 'Установка смесителя',
        reason: 'quality',
        description: 'Претензия к качеству работ',
        status: 'rejected',
        createdAt: DateTime(2025, 1, 12, 16, 40),
      ),
    ]);
    await captureScreen(t, 'pro64', DisputesScreen(api: disputesApi));
    await captureScreen(t, 'pro76', SupportScreen(api: tripApi()));
  });

  testWidgets('capture confirm screens 22 28 30 32', skip: !shotsEnabled, (t) async {
    Job rich(JobStatus st) => Job(
      id: 'r',
      status: st,
      serviceTitle: 'Установка смесителя',
      slot: DateTime(2026, 12, 14, 14),
      slotEnd: DateTime(2026, 12, 14, 16),
      startedAt: DateTime.now().subtract(const Duration(minutes: 12, seconds: 34)),
      acceptedAt: DateTime(2026, 12, 14, 10, 24),
      enRouteAt: DateTime(2026, 12, 14, 11, 10),
      arrivedAt: DateTime(2026, 12, 14, 11, 32),
      street: 'Алматы, ул. Абая, 150',
      apartment: 'кв. 45',
      note: 'Демонтаж старого смесителя, установка нового смесителя, проверка герметичности.',
      version: 1,
      orderNumber: '4587',
      customerName: 'Айнур М.',
      materialsNeeded: true,
      latitude: 43.24,
      longitude: 76.89,
    );
    Future<void> openAction(String triggerKey) async {
      await t.pumpAndSettle();
      for (var i = 0; i < 10; i++) {
        if (find.byKey(Key(triggerKey)).evaluate().isNotEmpty) break;
        await t.drag(find.byType(ListView).first, const Offset(0, -250));
        await t.pumpAndSettle();
      }
      await t.ensureVisible(find.byKey(Key(triggerKey)));
      await t.pumpAndSettle();
      await t.tap(find.byKey(Key(triggerKey)));
      await t.pumpAndSettle();
    }

    await captureScreen(
      t,
      'pro22',
      JobScreen(job: rich(JobStatus.assigned), api: tripApi()),
      settle: (_) => openAction('action-accept'),
    );
    await captureScreen(
      t,
      'pro28',
      JobScreen(job: rich(JobStatus.accepted), api: tripApi()),
      settle: (_) => openAction('action-depart'),
    );
    await captureScreen(
      t,
      'pro30',
      JobScreen(job: rich(JobStatus.enRoute), api: tripApi()),
      settle: (_) => openAction('action-arrive'),
    );
    await captureScreen(
      t,
      'pro32',
      JobScreen(job: rich(JobStatus.arrived), api: tripApi()),
      settle: (_) => openAction('action-start'),
    );
    await captureScreen(
      t,
      'pro23',
      JobScreen(job: rich(JobStatus.assigned), api: tripApi()),
      settle: (_) => openAction('action-decline'),
    );
  });

  testWidgets('capture account states 5 8 9', skip: !shotsEnabled, (t) async {
    final waiting = tripApi()
      ..meError = const JobsApiException(403, 'not_a_specialist');
    await captureScreen(t, 'pro05', shell(waiting));
    final restricted = tripApi()
      ..meError = const JobsApiException(403, 'account_restricted');
    await captureScreen(t, 'pro08', shell(restricted));
    final deactivated = tripApi()
      ..meError = const JobsApiException(403, 'specialist_deactivated');
    await captureScreen(t, 'pro09', shell(deactivated));
  });

  testWidgets('capture empty states 81-88', skip: !shotsEnabled, (t) async {
    const logical = Size(369, 800);
    Future<void> ordersSeg(String name, String seg) async {
      final api = ui.FakeApi([]);
      await captureScreen(
        t,
        name,
        shell(api),
        logical: logical,
        settle: (t) async {
          await t.pumpAndSettle();
          await tab(t, 'tab-orders');
          await t.tap(find.byKey(Key(seg)));
          await t.pumpAndSettle();
        },
      );
    }

    await ordersSeg('pro81', 'seg-fresh');
    await ordersSeg('pro82', 'seg-active');
    await ordersSeg('pro83', 'seg-history');
    await captureScreen(
      t,
      'pro85',
      ReviewsScreen(api: ui.FakeApi([])),
      logical: logical,
    );
    final offline = ui.FakeApi([])..listError = const JobsApiException(0, 'offline');
    await captureScreen(
      t,
      'pro86',
      shell(offline),
      logical: logical,
      settle: (t) async {
        await t.pumpAndSettle();
        await tab(t, 'tab-orders');
      },
    );
    final broken = ui.FakeApi([])..listError = const JobsApiException(500, 'internal_error');
    await captureScreen(
      t,
      'pro87',
      shell(broken),
      logical: logical,
      settle: (t) async {
        await t.pumpAndSettle();
        await tab(t, 'tab-orders');
      },
    );
    final gated = tripApi()..listGate = Completer<void>();
    await captureScreen(
      t,
      'pro88',
      shell(gated),
      logical: logical,
      settle: (t) async {
        await t.pump(const Duration(milliseconds: 100));
      },
    );
  });

  testWidgets('capture linked success and map 6 26', skip: !shotsEnabled, (t) async {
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
            CustomPaint(painter: _FakeMapPainter()),
      ),
    );
  });

  testWidgets('capture profile sub-screens', skip: !shotsEnabled, (t) async {
    Future<void> profileTap(
      String name,
      String key, {
      bool narrow = false,
      ui.FakeApi? api,
      String? secondKey,
    }) async {
      await captureScreen(
        t,
        name,
        shell(api ?? tripApi()),
        logical: narrow ? const Size(369, 800) : const Size(512, 768),
        settle: (t) async {
          await t.pumpAndSettle();
          await tab(t, 'tab-profile');
          for (var i = 0; i < 8; i++) {
            if (find.byKey(Key(key)).evaluate().isNotEmpty) break;
            await t.drag(find.byType(ListView).first, const Offset(0, -250));
            await t.pumpAndSettle();
          }
          await t.ensureVisible(find.byKey(Key(key)));
          await t.pumpAndSettle();
          await t.tap(find.byKey(Key(key)));
          await t.pumpAndSettle();
          if (secondKey != null) {
            await t.tap(find.byKey(Key(secondKey)));
            await t.pumpAndSettle();
          }
        },
      );
    }

    await profileTap('pro67', 'profile-data');
    await profileTap('pro68', 'profile-company');
    final specApi = tripApi();
    specApi.meData = const ProMe(
      name: 'Тестовый мастер',
      partnerName: 'Тестовая компания',
      available: true,
      publishedReviews: 0,
      totalReviews: 0,
      completedJobs: 0,
      specialtyRu: 'Мастер по сантехнике',
      specialtyKk: 'Сантехник шебері',
      specialtyEn: 'Plumber',
      verified: true,
      experienceYears: 7,
    );
    await profileTap('pro69', 'profile-spec', api: specApi);
    await profileTap('pro73', 'profile-security');
    await profileTap('pro76help', 'profile-help');
    await profileTap('pro80', 'sign-out', narrow: true);
    await profileTap('pro71', 'profile-language', narrow: true);
    await profileTap('pro72', 'profile-theme', narrow: true);
    await profileTap(
      'pro74',
      'profile-security',
      narrow: true,
      secondKey: 'security-passkey',
    );
    await profileTap(
      'pro75',
      'profile-security',
      narrow: true,
      secondKey: 'security-devices',
    );
    // pro59 (company schedule, ref 59 at 800x1600) is captured separately with
    // its native aspect in 'capture company schedule 59 60' below.
  });

  testWidgets('capture support flows 77 78 79', skip: !shotsEnabled, (t) async {
    final empty = tripApi();
    await captureScreen(
      t,
      'pro77',
      SupportScreen(api: empty),
      logical: const Size(369, 800),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('support-new')));
        await t.pumpAndSettle();
      },
    );
    final seeded = tripApi();
    seeded.supportData.add(
      SupportReq(
        id: 'sr1',
        category: 'order',
        message: 'Не открывается заказ, нужна помощь',
        status: 'open',
        createdAt: DateTime(2026, 12, 14, 10, 30),
      ),
    );
    await captureScreen(
      t,
      'pro78',
      SupportScreen(api: seeded),
      logical: const Size(369, 800),
    );
    await captureScreen(
      t,
      'pro79',
      SupportScreen(api: seeded),
      logical: const Size(369, 800),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('support-sr1')));
        await t.pumpAndSettle();
      },
    );
    // Ref 37: the reschedule decision reaches Pro as a support thread reply
    // (no structured result screen/endpoint exists) - captured as-is.
    final reschedule = tripApi();
    reschedule.supportData.add(
      SupportReq(
        id: 'sr37',
        category: 'order',
        bookingId: 'b37',
        message: 'Прошу перенести заказ на 30 января, 14:00',
        status: 'answered',
        reply: 'Клиент согласовал перенос',
        createdAt: DateTime(2026, 12, 14, 10, 30),
      ),
    );
    reschedule.supportMsgs['sr37'] = [
      ThreadMsg(
        id: 'm1',
        authorRole: 'pro',
        body: 'Прошу перенести заказ на 30 января, 14:00. Клиент подтвердил по телефону.',
        createdAt: DateTime(2026, 12, 14, 10, 30),
      ),
      ThreadMsg(
        id: 'm2',
        authorRole: 'control',
        body: 'Клиент согласовал перенос. Жду вас в новое время.',
        createdAt: DateTime(2026, 12, 14, 11, 0),
      ),
    ];
    await captureScreen(
      t,
      'pro37',
      SupportScreen(api: reschedule),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('support-sr37')));
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture completion 53 54 55', skip: !shotsEnabled, (t) async {
    final api = tripApi();
    final job = api.jobs.firstWhere((j) => j.status == JobStatus.inProgress);
    // Seed the server truth the report screens render: an approved estimate
    // (works + materials, 6 100 ₸) and uploaded before/after photos.
    api.estimates_.add(
      const Estimate(
        id: 'e1',
        kind: EstimateKind.estimate,
        title: 'Ремонт смесителя',
        amountTenge: 6100,
        status: EstimateStatus.approved,
        lines: [
          EstimateLine(
            kind: EstimateLineKind.service,
            title: 'Диагностика смесителя',
            qty: 1,
            unit: 'шт',
            unitPriceTenge: 0,
          ),
          EstimateLine(
            kind: EstimateLineKind.service,
            title: 'Замена картриджа смесителя',
            qty: 1,
            unit: 'шт',
            unitPriceTenge: 0,
          ),
          EstimateLine(
            kind: EstimateLineKind.service,
            title: 'Проверка герметичности и тест',
            qty: 1,
            unit: 'шт',
            unitPriceTenge: 0,
          ),
          EstimateLine(
            kind: EstimateLineKind.material,
            title: 'Картридж для смесителя (35 мм)',
            qty: 1,
            unit: 'шт',
            unitPriceTenge: 5500,
          ),
          EstimateLine(
            kind: EstimateLineKind.material,
            title: 'Уплотнительное кольцо',
            qty: 2,
            unit: 'шт',
            unitPriceTenge: 300,
          ),
        ],
      ),
    );
    for (var i = 1; i <= 3; i++) {
      api.photos_.add(
        JobPhoto(
          id: 'before$i',
          kind: PhotoKind.before,
          status: PhotoStatus.uploaded,
          sizeBytes: 1000,
        ),
      );
      api.photos_.add(
        JobPhoto(
          id: 'after$i',
          kind: PhotoKind.after,
          status: PhotoStatus.uploaded,
          sizeBytes: 1000,
        ),
      );
    }

    Future<void> toReport(WidgetTester t) async {
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('action-complete')));
      await t.pumpAndSettle();
    }

    await captureScreen(
      t,
      'pro53',
      JobScreen(job: job, api: api),
      logical: const Size(400, 800),
      settle: toReport,
    );
    await captureScreen(
      t,
      'pro54',
      JobScreen(job: job, api: api),
      logical: const Size(400, 800),
      settle: (t) async {
        await toReport(t);
        await t.tap(find.byKey(const Key('final-continue')));
        await t.pumpAndSettle();
      },
    );
    await captureScreen(
      t,
      'pro55',
      JobScreen(job: job, api: api),
      logical: const Size(450, 800),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('action-complete')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('final-continue')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('action-confirm')));
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture sign-in 2 3', skip: !shotsEnabled, (t) async {
    IdentitySession fakeSession() => IdentitySession(
      config: IdentityConfig.forApp(
        IdentityApp.pro,
        issuer: 'https://idp.test/realms/zangar-dev',
      ),
      store: InMemoryStore(),
      browser: _FakeBrowser(),
    );
    await captureScreen(
      t,
      'pro02',
      SignInScreen(auth: ProAuth(session: fakeSession())),
      logical: const Size(400, 800),
    );
    await captureScreen(
      t,
      'pro03',
      SignInScreen(
        auth: ProAuth(session: fakeSession()),
        requestPhoneCode: (phone) async => NativePhoneChallenge(
          txn: 'capture-txn',
          codeLength: 6,
          resendAfter: const Duration(seconds: 60),
          expiresIn: const Duration(minutes: 5),
          cooldown: false,
          pkce: PkceSession(),
          sentAt: DateTime.now(),
        ),
        verifyPhoneCode: (challenge, code) async {},
      ),
      logical: const Size(450, 800),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.enterText(
          find.byKey(const Key('phone-field')),
          '+77019990003',
        );
        await t.tap(find.byKey(const Key('phone-submit')));
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture photo flow 46 49 50 51 52', skip: !shotsEnabled, (t) async {
    final png = Uint8List.fromList(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8Xw8AAwMCAO+ip1sAAAAASUVORK5CYII=',
      ),
    );
    Widget section(JobStatus status, PhotoUploader uploader) => Scaffold(
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PhotosSection(
            jobId: 'j',
            status: status,
            api: tripApi(),
            picker: _FakePicker(png),
            uploader: uploader,
          ),
        ],
      ),
    );
    final jobApi = tripApi();
    final inProgressJob = jobApi.jobs.firstWhere(
      (j) => j.status == JobStatus.inProgress,
    );
    Future<void> openKind(String key) async {
      await t.pumpAndSettle();
      for (var i = 0; i < 10; i++) {
        if (find.byKey(Key(key)).evaluate().isNotEmpty) break;
        await t.drag(find.byType(ListView).first, const Offset(0, -250));
        await t.pumpAndSettle();
      }
      await t.ensureVisible(find.byKey(Key(key)));
      await t.pumpAndSettle();
      await t.tap(find.byKey(Key(key)));
      await t.pumpAndSettle();
    }

    await captureScreen(
      t,
      'pro46',
      JobScreen(job: inProgressJob, api: jobApi),
      logical: const Size(400, 800),
      settle: (_) => openKind('photo-kind-before'),
    );
    await captureScreen(
      t,
      'pro52',
      JobScreen(job: inProgressJob, api: jobApi),
      logical: const Size(450, 800),
      settle: (_) => openKind('photo-kind-after'),
    );
    await captureScreen(
      t,
      'pro49',
      section(JobStatus.inProgress, _FakeUploader()),
      logical: const Size(400, 800),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('photo-camera')));
        await t.pumpAndSettle();
      },
    );
    final gate = Completer<void>();
    await captureScreen(
      t,
      'pro50',
      section(JobStatus.inProgress, _FakeUploader(gate: gate)),
      logical: const Size(400, 800),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('photo-camera')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('photo-send')));
        await t.pump();
        await t.pump(const Duration(milliseconds: 120));
      },
    );
    await captureScreen(
      t,
      'pro51',
      section(JobStatus.inProgress, _FakeUploader(fail: true)),
      logical: const Size(400, 800),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('photo-camera')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('photo-send')));
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture company schedule 59 60', skip: !shotsEnabled, (t) async {
    final api = tripApi();
    api.scheduleData.addAll([
      for (var d = 1; d <= 5; d++)
        ProScheduleDay(weekday: d, start: '09:00', end: '18:00'),
    ]);
    await captureScreen(
      t,
      'pro59',
      shell(api),
      logical: const Size(400, 800),
      settle: (t) async {
        await t.pumpAndSettle();
        await tab(t, 'tab-schedule');
        for (var i = 0; i < 8; i++) {
          if (find.byKey(const Key('company-schedule')).evaluate().isNotEmpty) {
            break;
          }
          await t.drag(find.byType(Scrollable).first, const Offset(0, -250));
          await t.pumpAndSettle();
        }
        await t.ensureVisible(find.byKey(const Key('company-schedule')));
        await t.pumpAndSettle();
      },
    );
    await captureScreen(
      t,
      'pro60',
      AvailabilityScreen(api: tripApi(), initialAvailable: true),
      logical: const Size(369, 800),
    );
  });

  testWidgets('capture estimate preview 41', skip: !shotsEnabled, (t) async {
    final job = Job(
      id: 'r',
      status: JobStatus.arrived,
      serviceTitle: 'Ремонт смесителя на кухне',
      slot: DateTime(2026, 1, 30, 14),
      slotEnd: DateTime(2026, 1, 30, 17),
      street: 'Алматы, ул. Сатпаева, 90',
      apartment: 'кв. 45',
      version: 1,
      orderNumber: 'ZP-01458',
      customerName: 'Айгерім Н.',
    );
    await captureScreen(
      t,
      'pro41',
      EstimateEditorScreen(
        api: tripApi(),
        jobId: 'r',
        initialTitle: 'Ремонт смесителя на кухне',
        orderNumber: 'ZP-01458',
        job: job,
        onCall: () {},
        onDirections: () async {},
      ),
      settle: (t) async {
        await t.pumpAndSettle();
        Future<void> addLine(String kindKey, String title, String price) async {
          await t.ensureVisible(find.byKey(const Key('est-add-line')));
          await t.pumpAndSettle();
          await t.tap(find.byKey(const Key('est-add-line')));
          await t.pumpAndSettle();
          await t.tap(find.byKey(Key(kindKey)));
          await t.enterText(find.byKey(const Key('line-title')), title);
          await t.enterText(find.byKey(const Key('line-price')), price);
          await t.tap(find.byKey(const Key('line-save')));
          await t.pumpAndSettle();
        }

        await addLine('line-kind-service', 'Замена смесителя', '12000');
        await addLine('line-kind-material', 'Смеситель для кухни', '24900');
        await t.tap(find.byKey(const Key('est-send')));
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture estimate lines 39 40', skip: !shotsEnabled, (t) async {
    await captureScreen(
      t,
      'pro39',
      const EstimateLineScreen(),
      statusInset: 24,
      settle: (t) async {
        await t.pumpAndSettle();
        await t.enterText(
          find.byKey(const Key('line-title')),
          'Установка смесителя',
        );
        await t.enterText(find.byKey(const Key('line-price')), '25000');
        await t.pumpAndSettle();
      },
    );
    await captureScreen(
      t,
      'pro40',
      const EstimateLineScreen(
        initial: EstimateLine(kind: EstimateLineKind.service, title: 'Замена картриджа смесителя', qty: 1, unit: 'шт', unitPriceTenge: 12000),
        orderTitle: 'Ремонт смесителя на кухне',
        orderNumber: 'ZP-01458',
      ),
      statusInset: 24,
    );
  });
}
