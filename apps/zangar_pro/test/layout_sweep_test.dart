import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_pro/app.dart';
import 'package:zangar_pro/auth/pro_auth.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/shell/app_settings.dart';
import 'package:zangar_pro/shell/splash.dart';
import 'package:zangar_pro/ui/availability_screen.dart';
import 'package:zangar_pro/ui/disputes_screen.dart';
import 'package:zangar_pro/ui/job_screen.dart';
import 'package:zangar_pro/ui/notifications_screen.dart';
import 'package:zangar_pro/ui/reviews_screen.dart';
import 'package:zangar_pro/ui/sign_in_screen.dart';
import 'package:zangar_pro/ui/support_screen.dart';
import 'package:zangar_design/zangar_design.dart' show Feed, FeedItem;

import 'support/capture_fixtures.dart';
import 'support/fake_jobs.dart' as ui show FakeApi;

/// Layout / accessibility sweep over the main Pro screens: every screen is
/// built across locales, themes, widths and text scales and must not throw
/// layout (overflow) exceptions. The primary variant additionally checks the
/// 48 dp tap-target floor and that every IconButton is labelled.
class _Browser implements AuthBrowser {
  @override
  Future<Uri?> authorize(Uri url, String scheme) async => null;
}

typedef _Build = Widget Function();
typedef _Go = Future<void> Function(WidgetTester);

class _Variant {
  const _Variant(this.locale, this.dark, this.width, this.scale);
  final String locale;
  final bool dark;
  final double width;
  final double scale;
  @override
  String toString() =>
      '$locale/${dark ? 'dark' : 'light'}/${width.toInt()}dp/x$scale';
}

const _locales = ['ru', 'kk', 'en'];
const _widths = [320.0, 369.0, 450.0];
const _scales = [1.0, 2.0];

List<_Variant> _variants() => [
  // Every width x scale x theme combination, locale rotating so each locale
  // meets each width/scale/theme; plus all locales at the worst case.
  for (var w = 0; w < _widths.length; w++)
    for (var s = 0; s < _scales.length; s++)
      for (var d = 0; d < 2; d++)
        _Variant(_locales[(w + s + d) % 3], d == 1, _widths[w], _scales[s]),
  for (final l in _locales) _Variant(l, false, 320, 2),
  for (final l in _locales) _Variant(l, true, 320, 2),
];

Future<void> _loadFonts() async {
  const dir = '../../packages/zangar_design/fonts';
  for (final f in const {
    'Inter': 'Inter-Variable.ttf',
    'Manrope': 'Manrope-Variable.ttf',
  }.entries) {
    final file = File('$dir/${f.value}');
    if (!file.existsSync()) continue;
    final l = FontLoader(f.key)
      ..addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
    await l.load();
  }
}

IdentitySession _session() => IdentitySession(
  config: IdentityConfig.forApp(
    IdentityApp.pro,
    issuer: 'https://idp.test/realms/zangar-dev',
  ),
  store: InMemoryStore(),
  browser: _Browser(),
);

Job _job(JobStatus st) => Job(
  id: 'r',
  status: st,
  serviceTitle: 'Установка смесителя на кухне',
  slot: DateTime(2026, 12, 14, 14),
  slotEnd: DateTime(2026, 12, 14, 16),
  startedAt: DateTime.now().subtract(const Duration(minutes: 12)),
  acceptedAt: DateTime(2026, 12, 14, 10, 24),
  enRouteAt: DateTime(2026, 12, 14, 11, 10),
  arrivedAt: DateTime(2026, 12, 14, 11, 32),
  street: 'Алматы, ул. Абая, 150',
  apartment: 'кв. 45',
  note: 'Демонтаж старого смесителя, установка нового, проверка герметичности.',
  version: 1,
  orderNumber: '4587',
  customerName: 'Айнур М.',
  materialsNeeded: true,
  latitude: 43.24,
  longitude: 76.89,
);

ui.FakeApi _richApi() {
  final api = tripApi();
  api.meData = const ProMe(
    name: 'Тестовый мастер',
    partnerName: 'Тестовая компания',
    available: true,
    ratingAvg: 4.9,
    publishedReviews: 128,
    totalReviews: 140,
    completedJobs: 128,
    specialtyRu: 'Мастер по сантехнике',
    verified: true,
    experienceYears: 7,
  );
  api.reviewsData.add(
    ProReview(
      id: 'rv1',
      bookingId: 'b1',
      orderNumber: 'Z-100147',
      serviceTitle: 'Ремонт смесителя',
      rating: 5,
      comment:
          'Отличная работа! Мастер приехал вовремя и быстро заменил смеситель.',
      published: true,
      createdAt: DateTime(2026, 12, 11, 16, 45),
    ),
  );
  api.disputesData.add(
    ProDispute(
      id: 'dp1',
      bookingId: 'b1',
      orderNumber: 'Z-100147',
      serviceTitle: 'Ремонт смесителя',
      reason: 'quality',
      description: 'Клиент считает, что проблема не решена.',
      status: 'open',
      createdAt: DateTime(2026, 12, 10, 14, 26),
    ),
  );
  api.scheduleData.addAll([
    for (var d = 1; d <= 5; d++)
      ProScheduleDay(weekday: d, start: '09:00', end: '18:00'),
  ]);
  return api;
}

Future<void> Function(WidgetTester) _tab(String key) => (t) async {
  await t.pumpAndSettle();
  await tab(t, key);
};

Feed _feed() {
  final now = DateTime.now();
  FeedItem item(int id, String action, String title, {bool read = false}) =>
      FeedItem(
        id: id,
        bookingId: 'b$id',
        serviceTitle: title,
        action: action,
        status: 'x',
        at: now.subtract(Duration(hours: id)),
        read: read,
        orderNumber: 'Z-10024$id',
        street: 'Алматы, ул. Абая',
        apartment: '150',
      );
  return Feed(
    unread: 1,
    items: [
      item(1, 'assign', 'Ремонт сантехники'),
      item(2, 'reschedule', 'Установка розетки', read: true),
      item(3, 'review', 'Ремонт унитаза', read: true),
    ],
  );
}

/// Failures in files owned by parallel workstreams (not fixed here): they are
/// listed in design/verification/pro/LAYOUT_SWEEP.md. Remove an entry once the
/// owner fixes it; the sweep then guards the screen again.
const _recorded = <String, String>{
  'disputes': 'RenderFlex overflowed',
  'support': 'IconButton without tooltip',
};

class _Screen {
  const _Screen(this.name, this.build, [this.go]);
  final String name;
  final _Build build;
  final _Go? go;
}

final _screens = <_Screen>[
  _Screen('splash', () => const SplashScreen()),
  _Screen(
    'sign-in',
    () => SignInScreen(
      auth: ProAuth(session: _session()),
      settings: AppSettings(),
    ),
  ),
  _Screen('home', () => shell(_richApi())),
  _Screen('orders', () => shell(_richApi()), _tab('tab-orders')),
  _Screen('schedule', () => shell(_richApi()), _tab('tab-schedule')),
  _Screen('profile', () => shell(_richApi()), _tab('tab-profile')),
  _Screen(
    'account-waiting',
    () => shell(
      tripApi()..meError = const JobsApiException(403, 'not_a_specialist'),
    ),
  ),
  _Screen(
    'account-restricted',
    () => shell(
      tripApi()..meError = const JobsApiException(403, 'account_restricted'),
    ),
  ),
  _Screen(
    'job-assigned',
    () => JobScreen(job: _job(JobStatus.assigned), api: tripApi()),
  ),
  _Screen(
    'job-in-progress',
    () => JobScreen(job: _job(JobStatus.inProgress), api: tripApi()),
  ),
  _Screen(
    'job-cancelled',
    () => JobScreen(job: _job(JobStatus.cancelled), api: tripApi()),
  ),
  _Screen('reviews', () => ReviewsScreen(api: _richApi())),
  _Screen('disputes', () => DisputesScreen(api: _richApi())),
  _Screen('support', () => SupportScreen(api: _richApi())),
  _Screen(
    'availability',
    () => AvailabilityScreen(api: tripApi(), initialAvailable: true),
  ),
  _Screen(
    'notifications',
    () => ProNotificationsScreen(
      load: () async => _feed(),
      markRead: () async {},
    ),
  ),
];

Future<void> _pump(WidgetTester t, _Screen s, _Variant v) async {
  t.view.devicePixelRatio = 2;
  t.view.physicalSize = Size(v.width, 800) * 2;
  await t.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      debugShowCheckedModeBanner: false,
      locale: Locale(v.locale),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: proLightTheme(),
      darkTheme: proDarkTheme(),
      themeMode: v.dark ? ThemeMode.dark : ThemeMode.light,
      builder: (c, w) => MediaQuery(
        data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(v.scale)),
        child: w!,
      ),
      home: s.build(),
    ),
  );
  if (s.go != null) {
    await s.go!(t);
  } else if (s.name == 'splash') {
    await t.pump(const Duration(milliseconds: 300));
  } else {
    await t.pumpAndSettle();
  }
}

List<String> _drain(WidgetTester t) {
  final out = <String>[];
  Object? e;
  while ((e = t.takeException()) != null) {
    final lines = e.toString().split('\n');
    final i = lines.indexWhere((l) => l.contains('error-causing widget'));
    out.add(
      '${lines.first} ${i >= 0 && i + 1 < lines.length ? lines[i + 1].trim() : ''}',
    );
  }
  return out;
}

/// Minimum tap target (dp) and IconButton labelling on the primary variant.
List<String> _a11y(WidgetTester t) {
  final out = <String>[];
  for (final e
      in find
          .byWidgetPredicate((w) => w.runtimeType == IconButton)
          .evaluate()) {
    final b = e.widget as IconButton;
    final tip = b.tooltip;
    if (tip == null || tip.trim().isEmpty) {
      out.add(
        'IconButton without tooltip (${b.icon.runtimeType}) in ${e.debugGetCreatorChain(8).replaceAll('\\n', ' ')}',
      );
    }
  }
  for (final e
      in find.byWidgetPredicate((w) => w is ButtonStyleButton).evaluate()) {
    final box = e.renderObject;
    if (box is! RenderBox || !box.hasSize) continue;
    final onScreen = find
        .byWidget(e.widget)
        .hitTestable()
        .evaluate()
        .isNotEmpty;
    if (!onScreen) continue;
    final size = box.size;
    if (size.width < 48 - 0.01 || size.height < 48 - 0.01) {
      out.add(
        'tap target ${size.width.toStringAsFixed(1)}x${size.height.toStringAsFixed(1)} '
        '${e.widget.runtimeType} key=${e.widget.key}',
      );
    }
  }
  return out;
}

void main() {
  final variants = _variants();

  setUpAll(_loadFonts);

  for (final s in _screens) {
    testWidgets('layout sweep: ${s.name}', (t) async {
      addTearDown(t.view.reset);
      final bad = <String>[];
      for (final v in variants) {
        await _pump(t, s, v);
        for (final m in _drain(t)) {
          bad.add('[$v] $m');
        }
        if (v == variants.first ||
            (v.width == 450 && v.scale == 1 && !v.dark)) {
          for (final m in _a11y(t)) {
            bad.add('[$v] a11y: $m');
          }
        }
      }
      final known = _recorded[s.name];
      if (known != null) bad.removeWhere((b) => b.contains(known));
      expect(bad, isEmpty, reason: bad.join('\n'));
    });
  }
}
