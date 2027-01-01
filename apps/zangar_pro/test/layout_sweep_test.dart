import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kunde_maps_sdk/kunde_maps_sdk.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_pro/app.dart';
import 'package:zangar_pro/auth/pro_auth.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/shell/app_settings.dart';
import 'package:zangar_pro/shell/splash.dart';
import 'package:zangar_pro/ui/availability_screen.dart';
import 'package:zangar_pro/ui/disputes_screen.dart';
import 'package:zangar_pro/ui/estimate_detail_screen.dart';
import 'package:zangar_pro/ui/estimate_editor_screen.dart';
import 'package:zangar_pro/ui/estimate_line_screen.dart';
import 'package:zangar_pro/ui/estimate_preview_screen.dart';
import 'package:zangar_pro/ui/job_decline_screen.dart';
import 'package:zangar_pro/ui/job_map_screen.dart';
import 'package:zangar_pro/ui/job_problem_screen.dart';
import 'package:zangar_pro/ui/job_reschedule_screen.dart';
import 'package:zangar_pro/ui/job_screen.dart';
import 'package:zangar_pro/ui/notifications_screen.dart';
import 'package:zangar_pro/ui/reviews_screen.dart';
import 'package:zangar_pro/ui/sign_in_screen.dart';
import 'package:zangar_pro/ui/support_screen.dart';
import 'package:zangar_design/zangar_design.dart' show CityTime, Feed, FeedItem;

import 'support/job_steps.dart';
import 'support/capture_fixtures.dart';
import 'support/dark_surface_scan.dart';
import 'support/pushed.dart' show tapLineKind;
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
  startedAt: CityTime.now().subtract(const Duration(minutes: 12)),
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
  final now = CityTime.now();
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
const _recorded = <String, String>{};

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
  _Screen('income', () => shell(_richApi()), _tab('tab-income')),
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
  _Screen(
    'reviews-unpublished',
    () => ReviewsScreen(
      api: _richApi()
        ..reviewsData.add(
          ProReview(
            id: 'rv2',
            bookingId: 'b2',
            orderNumber: 'Z-100138',
            serviceTitle: 'Установка розетки',
            rating: 4,
            comment: 'Качественно установил розетку.',
            published: false,
            createdAt: DateTime(2026, 12, 8, 12),
          ),
        ),
    ),
  ),
  _Screen('disputes', () => DisputesScreen(api: _richApi())),
  _Screen('support', () => SupportScreen(api: _richApi())),
  _Screen(
    'availability',
    () => AvailabilityScreen(
      api: tripApi()
        ..scheduleData.addAll([
          for (var d = 1; d <= 5; d++)
            ProScheduleDay(weekday: d, start: '09:00', end: '18:00'),
        ]),
      initialAvailable: true,
    ),
  ),
  _Screen(
    'notifications',
    () => ProNotificationsScreen(
      load: () async => _feed(),
      markRead: () async {},
    ),
  ),
];

const _lines = [
  EstimateLine(
    kind: EstimateLineKind.service,
    title: 'Замена смесителя',
    qty: 1,
    unit: 'услуга',
    unitPriceTenge: 12000,
  ),
  EstimateLine(
    kind: EstimateLineKind.material,
    title: 'Смеситель для кухни с длинным названием модели',
    qty: 2,
    unit: 'шт',
    unitPriceTenge: 24900,
  ),
];

/// Server truth for the report / photo screens: approved estimate + photos.
ui.FakeApi _reportApi() {
  final api = tripApi();
  api.estimates_.add(
    const Estimate(
      id: 'e1',
      kind: EstimateKind.estimate,
      title: 'Ремонт смесителя',
      amountTenge: 61800,
      status: EstimateStatus.approved,
      lines: _lines,
    ),
  );
  for (final k in [PhotoKind.before, PhotoKind.after]) {
    api.photos_.add(
      JobPhoto(
        id: '${k.name}1',
        kind: k,
        status: PhotoStatus.uploaded,
        sizeBytes: 1000,
      ),
    );
  }
  return api;
}

ui.FakeApi _supportApi() {
  final api = _richApi();
  api.supportData.add(
    SupportReq(
      id: 'sr1',
      category: 'order',
      message: 'Не открывается заказ, нужна помощь',
      status: 'open',
      createdAt: DateTime(2026, 12, 14, 10, 30),
    ),
  );
  api.supportMsgs['sr1'] = [
    ThreadMsg(
      id: 'm1',
      authorRole: 'pro',
      body: 'Здравствуйте! Не могу открыть детали заказа.',
      createdAt: DateTime(2026, 12, 14, 10, 30),
    ),
    ThreadMsg(
      id: 'm2',
      authorRole: 'control',
      body: 'Проверяем информацию, вернёмся с ответом в ближайшее время.',
      createdAt: DateTime(2026, 12, 14, 10, 40),
    ),
  ];
  return api;
}

/// Scrolls the vertical list until [key] is built and on screen.
Future<void> _reveal(WidgetTester t, String key) async {
  await t.pumpAndSettle();
  final f = find.byKey(Key(key));
  if (f.evaluate().isEmpty) {
    await t.scrollUntilVisible(
      f,
      200,
      maxScrolls: 80,
      scrollable: find
          .byWidgetPredicate((w) => w is Scrollable && w.axis == Axis.vertical)
          .first,
    );
  }
  await t.ensureVisible(f);
  await t.pumpAndSettle();
}

/// Scrolls to [key], then taps it.
_Go _open(String key) => (t) async {
  await _reveal(t, key);
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
};

_Go _seq(List<_Go> steps) => (t) async {
  for (final s in steps) {
    await s(t);
  }
};

_Go _profileSub(String key) => _seq([_tab('tab-profile'), _open(key)]);

Job _arrived() => _job(JobStatus.arrived);

Widget _signInCode() => SignInScreen(
  auth: ProAuth(session: _session()),
  settings: AppSettings(),
  requestPhoneCode: (phone) async => NativePhoneChallenge(
    txn: 'txn',
    codeLength: 6,
    resendAfter: const Duration(seconds: 60),
    expiresIn: const Duration(minutes: 5),
    cooldown: false,
    pkce: PkceSession(),
    sentAt: DateTime.now(),
  ),
  verifyPhoneCode: (challenge, code) async {},
);

Future<void> _toCode(WidgetTester t) async {
  await t.pumpAndSettle();
  await t.enterText(find.byKey(const Key('phone-field')), '+77019990003');
  await t.pump();
  await t.ensureVisible(find.byKey(const Key('phone-submit')));
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('phone-submit')));
  await t.pumpAndSettle();
}

Future<void> _fillLine(WidgetTester t) async {
  await t.pumpAndSettle();
  await t.enterText(find.byKey(const Key('line-title')), 'Установка смесителя');
  await t.enterText(find.byKey(const Key('line-price')), '25000');
  await t.pumpAndSettle();
}

Future<void> _editorWithLines(WidgetTester t) async {
  await t.pumpAndSettle();
  for (final (kind, title, price) in [
    ('line-kind-service', 'Замена смесителя', '12000'),
    ('line-kind-material', 'Смеситель для кухни', '24900'),
  ]) {
    await _open('est-add-line')(t);
    await tapLineKind(t, kind);
    await t.enterText(find.byKey(const Key('line-title')), title);
    await t.enterText(find.byKey(const Key('line-price')), price);
    await t.tap(find.byKey(const Key('line-save')));
    await t.pumpAndSettle();
  }
}

final _extraScreens = <_Screen>[
  _Screen(
    'job-map',
    () => JobMapScreen(
      job: _job(JobStatus.inProgress),
      onDirections: () {},
      onCall: () {},
      routeLoader: (d, l) async => RouteLeg(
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
      ),
      mapBuilder: (c, center, dark, lang, ready) =>
          ColoredBox(color: Color(dark ? 0xFF1B2127 : 0xFFF1EFE8)),
    ),
  ),
  _Screen(
    'estimate-editor',
    () => EstimateEditorScreen(
      api: tripApi(),
      jobId: 'r',
      initialTitle: 'Ремонт смесителя на кухне',
    ),
    _editorWithLines,
  ),
  _Screen('estimate-line-new', () => const Scaffold(body: EstimateLineSheet()), _fillLine),
  _Screen(
    'estimate-line-edit',
    () => const Scaffold(
      body: EstimateLineSheet(
        initial: EstimateLine(
          kind: EstimateLineKind.service,
          title: 'Замена картриджа смесителя',
          qty: 1,
          unit: 'шт',
          unitPriceTenge: 12000,
        ),
      ),
    ),
  ),
  _Screen(
    'estimate-preview',
    () => EstimatePreviewScreen(
      api: tripApi(),
      jobId: 'r',
      kind: EstimateKind.estimate,
      title: 'Замена и подключение смесителя',
      note: 'Предварительная оценка',
      lines: _lines,
    ),
  ),
  for (final st in [
    EstimateStatus.proposed,
    EstimateStatus.approved,
    EstimateStatus.rejected,
  ])
    _Screen(
      'estimate-detail-${st.name}',
      () => EstimateDetailScreen(
        estimate: Estimate(
          id: 'e1',
          kind: EstimateKind.estimate,
          title: 'Замена и подключение смесителя',
          amountTenge: 61800,
          status: st,
          lines: _lines,
        ),
        job: _arrived(),
        onWithdraw: () async {},
      ),
    ),
  _Screen(
    'photo-kind-before',
    () => JobScreen(job: _job(JobStatus.inProgress), api: _reportApi()),
    _open('photo-kind-before'),
  ),
  _Screen(
    'photo-kind-after',
    () => JobScreen(job: _job(JobStatus.inProgress), api: _reportApi()),
    _seq([_open('photo-kind-before'), (t) => t.ensureVisible(find.byKey(const Key('photos-after')))]),
  ),
  _Screen(
    'completion-review',
    () => JobScreen(job: _job(JobStatus.inProgress), api: _reportApi()),
    openCompletion,
  ),
  _Screen(
    'completion-review-photos',
    () => JobScreen(job: _job(JobStatus.inProgress), api: _reportApi()),
    _seq([openCompletion, _open('finish-photos')]),
  ),
  for (final st in [null, EstimateStatus.proposed, EstimateStatus.rejected])
    _Screen(
      'completion-blocked-${st?.name ?? 'none'}',
      () {
        final api = _reportApi()..estimates_.clear();
        if (st != null) {
          api.estimates_.add(Estimate(id: 'e1', kind: EstimateKind.estimate, title: 'Ремонт смесителя', amountTenge: 61800, status: st, lines: _lines));
        }
        return JobScreen(job: _job(JobStatus.inProgress), api: api);
      },
      openCompletion,
    ),
  _Screen(
    'decline',
    () => JobDeclineScreen(api: tripApi(), job: _job(JobStatus.assigned)),
  ),
  _Screen(
    'reschedule',
    () => JobRescheduleScreen(api: tripApi(), job: _job(JobStatus.accepted)),
  ),
  _Screen(
    'problem-report',
    () => JobProblemScreen(api: tripApi(), job: _arrived()),
  ),
  _Screen(
    'dispute-thread',
    () => DisputesScreen(api: _richApi()),
    _open('dispute-dp1'),
  ),
  _Screen(
    'support-thread',
    () => SupportScreen(api: _supportApi()),
    _open('support-sr1'),
  ),
  _Screen(
    'support-new',
    () => SupportScreen(api: _supportApi()),
    _open('support-new'),
  ),
  for (final k in const [
    'profile-data',
    'profile-spec',
    'profile-security',
    'profile-company',
    'profile-help',
  ])
    _Screen(k, () => shell(_richApi()), _profileSub(k)),
  for (final k in const ['settings-language', 'settings-theme'])
    _Screen(
      'profile-${k.substring(9)}',
      () => shell(_richApi()),
      _seq([_profileSub('profile-app-settings'), _open(k)]),
    ),
  _Screen('otp-code', _signInCode, _toCode),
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
    try {
      await s.go!(t);
    } on StateError catch (e) {
      throw StateError('${s.name} [$v]: navigation step failed: $e '
          '(pending layout: ${_drain(t)})');
    }
  } else if (s.name == 'splash') {
    await t.pump(const Duration(milliseconds: 300));
  } else {
    await t.pumpAndSettle();
  }
}

final _errors = <FlutterErrorDetails>[];

/// Collects every framework error (takeException would fold several into one
/// "Multiple exceptions" line) as `message  widget-location`.
List<String> _drain(WidgetTester t) {
  t.takeException();
  final out = <String>[];
  for (final d in _errors) {
    final full = d.toDiagnosticsNode().toStringDeep(minLevel: DiagnosticLevel.debug).split('\n');
    final where = full.where((l) => l.contains('.dart:')).join(' ').trim();
    out.add(
      '${d.exceptionAsString().split('\n').first} ${where.replaceAll(RegExp(r'file://\S*/zangar_pro/'), '')}',
    );
  }
  _errors.clear();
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
  for (final e in find.byType(ListTile).hitTestable().evaluate()) {
    final box = e.renderObject;
    if (box is RenderBox && box.hasSize && box.size.height < 48 - 0.01) {
      out.add('tap row ${box.size.height.toStringAsFixed(1)} dp ListTile');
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

  for (final s in [..._screens, ..._extraScreens]) {
    testWidgets('layout sweep: ${s.name}', (t) async {
      addTearDown(t.view.reset);
      final prev = FlutterError.onError;
      FlutterError.onError = (d) {
        _errors.add(d);
        // SWEEP_DUMP=1 prints the full report (widget locations) for triage.
        if (Platform.environment['SWEEP_DUMP'] != null) {
          FlutterError.dumpErrorToConsole(d);
        }
      };
      final bad = <String>[];
      for (final v in variants) {
        try {
          await _pump(t, s, v);
        } catch (_) {
          FlutterError.onError = prev;
          rethrow;
        }
        for (final m in _drain(t)) {
          bad.add('[$v] $m');
        }
        if (v.dark && v.width == 450 && v.scale == 1) {
          bad.addAll(scanLightSurfaces(t).map((m) => '[$v] dark: $m'));
        }
        if (v == variants.first ||
            (v.width == 450 && v.scale == 1 && !v.dark)) {
          for (final m in _a11y(t)) {
            bad.add('[$v] a11y: $m');
          }
        }
      }
      FlutterError.onError = prev;
      final known = _recorded[s.name];
      if (known != null) bad.removeWhere((b) => b.contains(known));
      expect(bad, isEmpty, reason: bad.join('\n'));
    });
  }
}
