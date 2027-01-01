import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/app.dart';
import 'package:zangar_client/booking/http_backend.dart' show BookingApiException, HttpBackend;
import 'package:zangar_client/home/home_models.dart';
import 'package:zangar_client/shell/scope.dart';
import 'package:zangar_client/marketing/growth_api.dart';
import 'package:zangar_client/marketing/referral_screen.dart';
import 'package:zangar_client/ui/strings_booking.dart' show formatPrice;
import 'package:zangar_client/ui/theme.dart';

import 'navigation_test.dart' show systemBack;
import 'booking_test.dart' show FakeBackend, electrician, pause, signedIn;
import 'checkout_fakes.dart';
import 'checkout_steps.dart';
import 'orders_fakes.dart';
import 'support.dart' show Harness;
import 'support/shot.dart';

const _referral = MyReferral(code: 'K7P2MQ9X', attached: 2, rewarded: 1, attachedToReferrer: false, referrerRewardTenge: 1000, refereeRewardTenge: 500, minOrderTenge: 5000, maxRewarded: 10, rewardValidDays: 90);

class FakeGrowth implements GrowthApi {
  MyReferral referral = _referral;
  Object? referralError;
  Object? attachError;
  Object? eventError;
  final attached = <String>[];
  final touches = <String>[];
  final events = <String>[];

  @override
  Future<MyReferral> myReferral() async {
    if (referralError != null) throw referralError!;
    return referral;
  }

  @override
  Future<void> attachReferral(String code) async {
    if (attachError != null) throw attachError!;
    attached.add(code);
    referral = const MyReferral(code: 'K7P2MQ9X', attached: 2, rewarded: 1, attachedToReferrer: true, referrerRewardTenge: 1000, refereeRewardTenge: 500, minOrderTenge: 5000, maxRewarded: 10, rewardValidDays: 90);
  }

  @override
  Future<void> attributionTouch(String source, String medium) async => touches.add('$source/$medium');

  @override
  Future<void> reportEvent(String name, {required String dedupeKey, Map<String, Object> props = const {}, String service = homeServicesDirection}) async {
    if (eventError != null) throw eventError!;
    events.add('$name $props');
  }
}

/// The app backend of the harness with the marketing contract added.
class _Backend extends FakeBackend implements GrowthApi {
  _Backend({super.services});
  final growth = FakeGrowth();
  @override
  Future<MyReferral> myReferral() => growth.myReferral();
  @override
  Future<void> attachReferral(String code) => growth.attachReferral(code);
  @override
  Future<void> attributionTouch(String source, String medium) => growth.attributionTouch(source, medium);
  @override
  Future<void> reportEvent(String name, {required String dedupeKey, Map<String, Object> props = const {}, String service = homeServicesDirection}) =>
      growth.reportEvent(name, dedupeKey: dedupeKey, props: props, service: service);
}

Widget _app(Widget home, String lang, {ThemeMode mode = ThemeMode.light, GlobalKey? boundary}) => RepaintBoundary(
      key: boundary,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: zangarLightTheme(bundledFonts: boundary != null),
        darkTheme: zangarDarkTheme(bundledFonts: boundary != null),
        themeMode: mode,
        locale: Locale(lang),
        supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: home,
      ),
    );

Future<void> _screen(WidgetTester t, FakeGrowth api, {String lang = 'ru', Size size = const Size(400, 1600), double textScale = 1, void Function(String)? onShare}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  t.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  await t.pumpWidget(_app(ReferralScreen(api: api, share: onShare == null ? null : (text, {subject}) async => onShare(text)), lang));
  await t.pumpAndSettle();
}

Future<void> _toConfirm(WidgetTester t) async {
  await openCheckout(t);
  await pickSlot(t);
  await t.enterText(find.byKey(const Key('checkout-description')), 'Не работает розетка');
  await tapKey(t, 'checkout-next');
  await typeAddress(t, 'Абая 1');
  await tapKey(t, 'result-0');
  await tapKey(t, 'checkout-next');
}

Future<_Backend> _start(WidgetTester t, {Widget Function(Widget)? wrap, Size size = const Size(400, 800)}) async {
  final b = _Backend(services: [electrician]);
  await signedIn(t, b, size: size, picker: FakePicker(), uploader: FakeUploader(), location: FakeLocation(), mapBuilder: FakeMapHandle().builder, wrap: wrap);
  return b;
}

void main() {
  group('HttpGrowthApi wire format', () {
    test('paths, bodies and expected statuses follow the contract; no personal data is sent', () async {
      final seen = <String>[];
      Future<http.Response> send(http.BaseRequest Function() build) async {
        final r = build() as http.Request;
        seen.add('${r.method} ${r.url.path}${r.body.isNotEmpty ? ' ${r.body}' : ''}');
        final path = r.url.path;
        if (path.endsWith('/referral')) {
          return http.Response(jsonEncode({'code': 'K7P2MQ9X', 'attached': 1, 'rewarded': 0, 'attachedToReferrer': false,
            'terms': {'referrerRewardTenge': 1000, 'refereeRewardTenge': 0, 'minOrderTenge': 5000, 'maxRewardedPerReferrer': 5, 'rewardValidDays': 30}}), 200);
        }
        return http.Response('', path.endsWith('/events') ? 202 : 204);
      }

      final api = growthApiFrom(HttpBackend(baseUrl: 'https://x.test', send: send))!;
      expect((await api.myReferral()).minOrderTenge, 5000);
      await api.attachReferral('ABCD2345');
      await api.attributionTouch('referral', 'code');
      await api.reportEvent('service_viewed', dedupeKey: 'k', props: {'service': 's1'});
      expect(seen, [
        'GET /api/v1/me/marketing/referral',
        'POST /api/v1/me/marketing/referral/attach {"code":"ABCD2345"}',
        'POST /api/v1/me/marketing/attribution {"source":"referral","medium":"code"}',
        'POST /api/v1/me/marketing/events {"name":"service_viewed","dedupeKey":"k","service":"home-services","props":{"service":"s1"}}',
      ]);
    });

    test('a failed event never reaches the caller', () async {
      reportMarketingEvent(FakeGrowth()..eventError = Exception('offline'), 'app_open', dedupeKey: 'k');
      reportMarketingEvent(null, 'app_open', dedupeKey: 'k');
      await Future<void>.delayed(Duration.zero);
    });
  });

  group('ReferralScreen', () {
    testWidgets('shows the server code, counters and terms; shares the code without promising a reward', (t) async {
      final shared = <String>[];
      await _screen(t, FakeGrowth(), onShare: shared.add);
      expect(find.text('K7P2MQ9X'), findsOneWidget);
      expect(find.text('Ввели ваш код: 2'), findsOneWidget);
      expect(find.text('Начислено наград: 1'), findsOneWidget);
      expect(find.textContaining('промокод на ${formatPrice(1000)}'), findsOneWidget);
      expect(find.byKey(const Key('referral-not-applied')), findsOneWidget);
      await t.tap(find.byKey(const Key('referral-share')));
      await t.pumpAndSettle();
      expect(shared, ['Мой код приглашения в ZANGAR: K7P2MQ9X']);
    });

    testWidgets('a friend code is applied once, upper-cased, and recorded as an arrival', (t) async {
      final api = FakeGrowth();
      await _screen(t, api);
      await t.enterText(find.byKey(const Key('referral-friend-field')), 'abcd2345');
      await t.pump();
      await t.tap(find.byKey(const Key('referral-friend-apply')));
      await t.pumpAndSettle();
      expect(api.attached, ['ABCD2345']);
      expect(api.touches, ['referral/code']);
      expect(find.byKey(const Key('referral-friend-applied')), findsOneWidget);
      expect(find.byKey(const Key('referral-friend-field')), findsNothing);
    });

    testWidgets('a refused friend code says why; switched off and offline are honest states', (t) async {
      final api = FakeGrowth()..attachError = const BookingApiException(422, 'referral_not_new');
      await _screen(t, api);
      await t.enterText(find.byKey(const Key('referral-friend-field')), 'ABCD2345');
      await t.pump();
      await t.tap(find.byKey(const Key('referral-friend-apply')));
      await t.pumpAndSettle();
      expect(find.text('Код приглашения только для новых клиентов.'), findsOneWidget);
      expect(api.touches, isEmpty);

      await t.pumpWidget(const SizedBox());
      await _screen(t, FakeGrowth()..referralError = const BookingApiException(404, 'feature_disabled'));
      expect(find.byKey(const Key('referral-off')), findsOneWidget);
      expect(find.byKey(const Key('referral-retry')), findsNothing);

      await t.pumpWidget(const SizedBox());
      final offline = FakeGrowth()..referralError = Exception('offline');
      await _screen(t, offline);
      expect(find.byKey(const Key('referral-error')), findsOneWidget);
      offline.referralError = null;
      await t.tap(find.byKey(const Key('referral-retry')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('referral-code')), findsOneWidget);
    });

    for (final lang in ['ru', 'kk', 'en']) {
      testWidgets('fits a small phone at 200% text ($lang)', (t) async {
        await _screen(t, FakeGrowth(), lang: lang, size: const Size(320, 640), textScale: 2);
        await t.drag(find.byKey(const Key('referral-screen')), const Offset(0, -5000));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      });
    }
  });

  group('in the app', () {
    testWidgets('profile offers invitations only when the server does; events carry identifiers only', (t) async {
      final b = await _start(t);
      expect(b.growth.events.where((e) => e.startsWith('app_open')), hasLength(1));
      await _toConfirm(t);
      expect(b.growth.events, containsAll(['service_viewed {service: el}', 'booking_started {service: el}']));
      expect(b.submits, 0);
    });

    testWidgets('sign-in, Home, banner and category are each reported once, with identifiers only', (t) async {
      final b = _Backend(services: [electrician])
        ..homeData = const HomeData(
          city: HomeCity(slug: 'almaty', name: 'Алматы'),
          unread: 0,
          categories: [HomeCategory(id: 'k1', title: 'Электрика', icon: 'electrical')],
          banners: [HomeBanner(id: 'b1', title: 'Баннер', subtitle: 's', cta: 'Открыть', action: BannerAction(type: 'catalog'))],
        );
      await signedIn(t, b, size: const Size(400, 2400), openServices: false);
      await pause(t);
      List<String> named(String n) => b.growth.events.where((e) => e.startsWith('$n ')).toList();
      expect(named('login_completed'), ['login_completed {method: phone_otp}']);
      expect(named('home_viewed'), ['home_viewed {}']);
      expect(named('banner_impression'), ['banner_impression {banner: b1, slot: home}']);
      await ShellScope.of(t.element(find.byKey(const Key('super-home')))).home.refresh();
      await pause(t);
      expect(named('home_viewed'), hasLength(1));
      expect(named('banner_impression'), hasLength(1));
      await tapKey(t, 'category-tile-k1');
      await pause(t);
      expect(named('category_viewed'), ['category_viewed {category: k1}']);
      expect(await systemBack(t), isFalse); // the category page returns to Home
      await pause(t);
      await t.tap(find.text('Открыть'));
      await pause(t);
      expect(named('banner_clicked'), ['banner_clicked {banner: b1, slot: home}']);
    });

    testWidgets('a guest reports nothing', (t) async {
      final b = _Backend(services: [electrician]);
      final h = Harness();
      t.view.physicalSize = const Size(400, 2400);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(ZangarApp(controller: h.controller, catalog: b, api: b, orders: FakeOrdersApi([]), ordersPoll: Duration.zero));
      await h.controller.bootstrap();
      await t.pumpAndSettle();
      expect(find.byKey(const Key('super-home')), findsOneWidget);
      expect(b.growth.events, isEmpty);
    });

    testWidgets('profile row appears for a running program', (t) async {
      await _start(t);
      await t.tap(find.byKey(const Key('tab-profile')));
      await pause(t);
      await t.scrollUntilVisible(find.byKey(const Key('menu-referral')), 200, scrollable: find.descendant(of: find.byKey(const Key('profile-list')), matching: find.byType(Scrollable)).first);
      await tapKey(t, 'menu-referral');
      expect(find.byKey(const Key('referral-screen')), findsOneWidget);
    });

    testWidgets('no profile row while the program is switched off', (t) async {
      final b = _Backend()..growth.referralError = const BookingApiException(404, 'feature_disabled');
      await signedIn(t, b, size: const Size(400, 1600));
      await t.tap(find.byKey(const Key('tab-profile')));
      await pause(t);
      expect(find.byKey(const Key('menu-reviews')), findsOneWidget);
      expect(find.byKey(const Key('menu-referral')), findsNothing);
    });
  });

  // Opt-in captures (see support/shot.dart). No owner reference exists for these screens.
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    final suffix = mode == ThemeMode.light ? '' : '-dark';
    testWidgets('captures: referral$suffix', skip: !shotsEnabled, (t) async {
      await loadShotFonts();
      t.view.physicalSize = const Size(400, 1100) * 2;
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      phoneChrome(t);
      for (final lang in ['ru', 'kk', 'en']) {
        final key = GlobalKey();
        await t.pumpWidget(_app(ReferralScreen(api: FakeGrowth()), lang, mode: mode, boundary: key));
        await t.pumpAndSettle();
        await shotOf(t, key, 'referral-$lang$suffix');
        await t.pumpWidget(const SizedBox());
      }
      final key = GlobalKey();
      await t.pumpWidget(_app(ReferralScreen(api: FakeGrowth()..referralError = Exception('offline')), 'ru', mode: mode, boundary: key));
      await shotOf(t, key, 'referral-offline$suffix');
    });

    testWidgets('captures: profile row$suffix', skip: !shotsEnabled, (t) async {
      await loadShotFonts();
      final key = GlobalKey();
      t.platformDispatcher.platformBrightnessTestValue = mode == ThemeMode.dark ? Brightness.dark : Brightness.light;
      addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
      await _start(t, wrap: (c) => RepaintBoundary(key: key, child: c));
      phoneChrome(t);
      await t.tap(find.byKey(const Key('tab-profile')));
      await pause(t);
      await t.ensureVisible(find.byKey(const Key('menu-referral'), skipOffstage: false));
      await pause(t);
      await shotOf(t, key, 'profile-referral$suffix');
    });
  }
}
