import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/app.dart';
import 'package:zangar_client/booking/http_backend.dart' show HttpBackend;
import 'package:zangar_client/home/home_models.dart';
import 'package:zangar_client/shell/scope.dart';
import 'package:zangar_client/marketing/growth_api.dart';

import 'navigation_test.dart' show systemBack;
import 'booking_test.dart' show FakeBackend, electrician, pause, signedIn;
import 'checkout_fakes.dart';
import 'checkout_steps.dart';
import 'orders_fakes.dart';
import 'support.dart' show Harness;

class FakeGrowth implements GrowthApi {
  Object? eventError;
  final touches = <String>[];
  final events = <String>[];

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
  Future<void> attributionTouch(String source, String medium) => growth.attributionTouch(source, medium);
  @override
  Future<void> reportEvent(String name, {required String dedupeKey, Map<String, Object> props = const {}, String service = homeServicesDirection}) =>
      growth.reportEvent(name, dedupeKey: dedupeKey, props: props, service: service);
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
        return http.Response('', r.url.path.endsWith('/events') ? 202 : 204);
      }

      final api = growthApiFrom(HttpBackend(baseUrl: 'https://x.test', send: send))!;
      await api.attributionTouch('referral', 'code');
      await api.reportEvent('service_viewed', dedupeKey: 'k', props: {'service': 's1'});
      expect(seen, [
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

  group('in the app', () {
    testWidgets('checkout events carry identifiers only', (t) async {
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

    // The Profile frame (127:104268) has no referral row.
    testWidgets('the profile has no invitation row', (t) async {
      await _start(t, size: const Size(400, 1600));
      await t.tap(find.byKey(const Key('tab-profile')));
      await pause(t);
      expect(find.byKey(const Key('menu-reviews')), findsOneWidget);
      expect(find.byKey(const Key('menu-referral')), findsNothing);
    });
  });
}
