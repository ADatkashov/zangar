import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/booking/http_backend.dart' show HttpBackend;
import 'package:zangar_client/marketing/consent_api.dart';
import 'package:zangar_client/marketing/consent_controller.dart';
import 'package:zangar_client/marketing/consent_screen.dart';
import 'package:zangar_client/marketing/http_consent_api.dart';
import 'package:zangar_client/ui/theme.dart';

const _off = MarketingConsent(push: false, sms: false, email: false, quietStartMinute: 1260, quietEndMinute: 540, maxPerWeek: 3);

class FakeConsentApi implements ConsentApi {
  FakeConsentApi([this.state = _off]);
  MarketingConsent state;
  Object? loadError;
  Object? saveError;
  final calls = <Map<String, Object?>>[];

  @override
  Future<MarketingConsent> consent() async {
    if (loadError != null) throw loadError!;
    return state;
  }

  @override
  Future<MarketingConsent> updateConsent({bool? push, int? quietStartMinute, int? quietEndMinute, int? maxPerWeek}) async {
    if (saveError != null) throw saveError!;
    calls.add({'push': push, 'start': quietStartMinute, 'end': quietEndMinute, 'max': maxPerWeek});
    state = state.copyWith(push: push, quietStartMinute: quietStartMinute, quietEndMinute: quietEndMinute, maxPerWeek: maxPerWeek);
    return state;
  }
}

void main() {
  group('ConsentController', () {
    test('a customer who never opted in starts with push off', () async {
      final ctl = ConsentController(FakeConsentApi());
      await ctl.load();
      expect(ctl.value!.push, isFalse);
      expect(ctl.failed, isFalse);
    });

    test('a failed first load is an honest error state', () async {
      final ctl = ConsentController(FakeConsentApi()..loadError = Exception('offline'));
      await ctl.load();
      expect(ctl.failed, isTrue);
      expect(ctl.value, isNull);
    });

    test('a change is sent to the server; a refusal restores the previous value', () async {
      final api = FakeConsentApi();
      final ctl = ConsentController(api);
      await ctl.load();
      await ctl.setPush(true);
      expect(ctl.value!.push, isTrue);
      expect(api.calls.single['push'], isTrue);
      api.saveError = Exception('offline');
      await ctl.setMaxPerWeek(5);
      expect(ctl.value!.maxPerWeek, 3); // rolled back
      expect(ctl.saveFailed, isTrue);
      api.saveError = null;
      await ctl.setMaxPerWeek(99);
      expect(ctl.value!.maxPerWeek, 7); // clamped to the contract
    });
  });

  group('HttpBackend consent wire format', () {
    test('GET and PUT /me/marketing/consent; only changed fields are sent', () async {
      final seen = <String>[];
      Future<http.Response> send(http.BaseRequest Function() build) async {
        final r = build();
        seen.add('${r.method} ${r.url}${r is http.Request && r.body.isNotEmpty ? ' ${r.body}' : ''}');
        return http.Response(jsonEncode({'push': true, 'sms': false, 'email': false, 'quietStartMinute': 1260, 'quietEndMinute': 540, 'maxPerWeek': 3}), 200, headers: {'content-type': 'application/json; charset=utf-8'});
      }

      final api = HttpConsentApi.of(HttpBackend(baseUrl: 'https://x.test', send: send));
      final got = await api.consent();
      expect(got.push, isTrue);
      expect(got.hasQuietHours, isTrue);
      await api.updateConsent(push: true);
      expect(seen, ['GET https://x.test/api/v1/me/marketing/consent', 'PUT https://x.test/api/v1/me/marketing/consent {"push":true}']);
    });
  });

  group('MarketingConsentScreen', () {
    Future<void> pumpScreen(WidgetTester t, ConsentApi api, {String lang = 'ru'}) async {
      t.view.physicalSize = const Size(400, 800) * 2;
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      t.platformDispatcher.localesTestValue = [Locale(lang)];
      addTearDown(t.platformDispatcher.clearLocalesTestValue);
      await t.pumpWidget(
        MaterialApp(
          theme: zangarLightTheme(),
          locale: Locale(lang),
          supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: MarketingConsentScreen(api: api),
        ),
      );
      await t.pumpAndSettle();
    }

    testWidgets('push is off by default and the quiet-hours and limit blocks appear only after opting in', (t) async {
      final api = FakeConsentApi();
      await pumpScreen(t, api);
      expect(find.byKey(const Key('marketing-consent-screen')), findsOneWidget);
      expect(tester(t, const Key('marketing-push-switch')).value, isFalse);
      expect(find.byKey(const Key('marketing-quiet-start')), findsNothing);
      expect(find.byKey(const Key('marketing-cap-value')), findsNothing);

      await t.tap(find.byKey(const Key('marketing-push-switch')));
      await t.pumpAndSettle();
      expect(api.calls.single['push'], isTrue);
      expect(find.text('21:00'), findsOneWidget);
      expect(find.text('09:00'), findsOneWidget);
      expect(find.text('3 в неделю'), findsOneWidget);
    });

    testWidgets('the weekly limit steps within 0..7 and 0 reads as «do not send»', (t) async {
      final api = FakeConsentApi(_off.copyWith(push: true, maxPerWeek: 1));
      await pumpScreen(t, api);
      await t.tap(find.byKey(const Key('marketing-cap-less')));
      await t.pumpAndSettle();
      expect(find.text('Не присылать акции'), findsOneWidget);
      expect(api.state.maxPerWeek, 0);
      await t.tap(find.byKey(const Key('marketing-cap-less'))); // disabled at 0
      await t.pumpAndSettle();
      expect(api.calls.length, 1);
    });

    testWidgets('quiet hours can be turned off and on again', (t) async {
      final api = FakeConsentApi(_off.copyWith(push: true));
      await pumpScreen(t, api);
      await t.tap(find.byKey(const Key('marketing-quiet-off')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('marketing-quiet-off-label')), findsOneWidget);
      expect(api.state.hasQuietHours, isFalse);
      await t.tap(find.byKey(const Key('marketing-quiet-enable')));
      await t.pumpAndSettle();
      expect(api.state.quietStartMinute, 1260);
      expect(api.state.quietEndMinute, 540);
    });

    testWidgets('a failed load shows the error with a retry that recovers', (t) async {
      final api = FakeConsentApi()..loadError = Exception('offline');
      await pumpScreen(t, api);
      expect(find.byKey(const Key('marketing-consent-error')), findsOneWidget);
      api.loadError = null;
      await t.tap(find.byKey(const Key('marketing-consent-retry')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('marketing-push-switch')), findsOneWidget);
    });

    testWidgets('a failed save puts the switch back and says why', (t) async {
      final api = FakeConsentApi()..saveError = Exception('offline');
      await pumpScreen(t, api);
      await t.tap(find.byKey(const Key('marketing-push-switch')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(tester(t, const Key('marketing-push-switch')).value, isFalse);
      expect(find.textContaining('Не удалось сохранить'), findsOneWidget);
    });

    testWidgets('English and Kazakh copy exist', (t) async {
      await pumpScreen(t, FakeConsentApi(), lang: 'en');
      expect(find.text('Offers in push notifications'), findsOneWidget);
      await pumpScreen(t, FakeConsentApi(), lang: 'kk');
      expect(find.text('Push-хабарламалардағы акциялар'), findsOneWidget);
    });
  });
}

Switch tester(WidgetTester t, Key key) => t.widget<Switch>(find.byKey(key));
