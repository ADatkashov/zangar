import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/app.dart';
import 'package:zangar_business/auth/biz_auth.dart';
import 'package:zangar_business/beauty/beauty_shell.dart';
import 'package:zangar_business/beauty/beauty_workspace.dart';
import 'package:zangar_business/beauty/booking_screen.dart';
import 'package:zangar_business/beauty/service_editor.dart';
import 'package:zangar_business/beauty/specialist_screen.dart';
import 'package:zangar_business/onboarding/onboarding_api.dart';
import 'package:zangar_business/shell/app_settings.dart';
import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_workspaces/zangar_workspaces.dart';

import 'beauty_fake.dart';
import 'order_fixtures.dart' show FakeApi;
import 'service_fixtures.dart';

import '../../../packages/zangar_app_lock/test/support/fakes.dart' show seedSession;

Future<void> _pump(WidgetTester t, Widget home, {String lang = 'ru'}) async {
  t.view.physicalSize = const Size(800, 1900);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
    theme: businessLightTheme(),
    locale: Locale(lang),
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: home,
  ));
  await t.pumpAndSettle();
}

Widget _shell(FakeBeauty f, {VoidCallback? signOut}) =>
    BeautyShell(api: f.api, settings: AppSettings(), onSignOut: signOut ?? () {});

Future<void> _tap(WidgetTester t, Finder finder) async {
  await t.ensureVisible(finder);
  await t.pumpAndSettle();
  await t.tap(finder);
  await t.pumpAndSettle();
}

class _Fixed implements MembershipProbe {
  _Fixed(this.result);
  final MembershipResult result;
  @override
  Future<MembershipResult> check() async => result;
}

class _Memory implements WorkspaceStore {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
}

void main() {
  testWidgets('home shows the next request, the counts and what comes later today in all three languages', (t) async {
    for (final (lang, title) in [('ru', 'Дальше сегодня'), ('kk', 'Бүгін әрі қарай'), ('en', 'Later today')]) {
      final f = FakeBeauty()
        ..firstDay = 0
        ..secondHour = 23;
      await _pump(t, _shell(f), lang: lang);
      expect(find.text(title), findsOneWidget, reason: lang);
      expect(find.byKey(const Key('booking-1')), findsOneWidget, reason: 'the earliest request');
      expect(find.byKey(const Key('booking-2')), findsOneWidget, reason: 'later today');
      expect(find.byKey(const Key('booking-3')), findsNothing, reason: 'one request card');
      expect(find.byKey(const Key('booking-4')), findsNothing, reason: 'completed is not ahead');
      expect(find.byKey(const Key('figure-3')), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    }
    // Nothing later today: the other days are behind "all bookings".
    await _pump(t, _shell(FakeBeauty()));
    expect(find.byKey(const Key('home-empty')), findsOneWidget);
    expect(find.byKey(const Key('booking-2')), findsNothing);
    await _tap(t, find.byKey(const Key('hero-bookings')));
    expect(find.byKey(const Key('booking-2')), findsOneWidget);
  });

  testWidgets('loading, offline, error with retry and empty states', (t) async {
    final f = FakeBeauty()..offline = true;
    await _pump(t, _shell(f));
    expect(find.text('Повторить'), findsOneWidget);
    f.offline = false;
    f.refusals['GET /partner/me'] = (500, 'boom');
    await _tap(t, find.text('Повторить'));
    expect(find.text('Не удалось загрузить'), findsOneWidget);
    f.refusals.clear();
    f.empty = true;
    await _tap(t, find.text('Повторить'));
    expect(find.byKey(const Key('home-empty')), findsOneWidget);
  });

  testWidgets('confirm sends the expected version and a stale version is told and reloaded', (t) async {
    final f = FakeBeauty();
    await _pump(t, BookingScreen(api: f.api, id: '1'));
    await _tap(t, find.byKey(const Key('act-confirm')));
    expect(f.log, contains('POST /partner/appointments/1/confirm?expectedVersion=3'));

    f.refusals['POST /partner/appointments/1/confirm'] = (409, 'stale_version');
    final reads = f.log.where((l) => l == 'GET /partner/appointments/1').length;
    await _tap(t, find.byKey(const Key('act-confirm')));
    expect(find.byType(SnackBar), findsOneWidget);
    expect(f.log.where((l) => l == 'GET /partner/appointments/1').length, reads + 1);
  });

  testWidgets('decline asks first; assigning a master sends the specialist', (t) async {
    final f = FakeBeauty();
    await _pump(t, BookingScreen(api: f.api, id: '1'));
    await _tap(t, find.byKey(const Key('act-decline')));
    expect(f.log.where((l) => l.startsWith('POST')), isEmpty);
    await _tap(t, find.byKey(const Key('beauty-dialog-ok')));
    expect(f.log, contains('POST /partner/appointments/1/decline?expectedVersion=3'));

    await _tap(t, find.byKey(const Key('act-master')));
    expect(find.byKey(const Key('master-m3')), findsNothing, reason: 'an unavailable master is not offered');
    await _tap(t, find.byKey(const Key('master-m1')));
    await _tap(t, find.byKey(const Key('master-assign')));
    expect(f.bodies['POST /partner/appointments/1/confirm'], {'specialistId': 'm1'});
  });

  testWidgets('each status offers only its actions', (t) async {
    for (final (status, present, absent) in [
      ('pending', ['confirm', 'master', 'decline'], ['reschedule', 'no-show', 'cancel', 'start']),
      ('confirmed', ['master', 'reschedule', 'no-show', 'cancel'], ['confirm', 'start']),
      ('accepted', ['start', 'reschedule', 'no-show', 'cancel'], ['confirm', 'master']),
      ('in_progress', ['complete'], ['cancel', 'reschedule', 'start']),
      ('cancelled', <String>[], ['confirm', 'start', 'complete', 'cancel']),
    ]) {
      final f = FakeBeauty()..appointmentStatus = status;
      await _pump(t, BookingScreen(key: UniqueKey(), api: f.api, id: '1'));
      for (final a in present) {
        expect(find.byKey(Key('act-$a')), findsOneWidget, reason: '$status $a');
      }
      for (final a in absent) {
        expect(find.byKey(Key('act-$a')), findsNothing, reason: '$status $a');
      }
    }
  });

  testWidgets('no-show is drawn before the start but only says when it applies', (t) async {
    final f = FakeBeauty()..appointmentStatus = 'assigned';
    await _pump(t, BookingScreen(api: f.api, id: '1'));
    await _tap(t, find.byKey(const Key('act-no-show')));
    expect(find.text('Отметить неявку можно только после начала времени записи.'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(f.log.where((l) => l.startsWith('POST')), isEmpty);
  });

  testWidgets('a pending request is rescheduled only after it is confirmed', (t) async {
    await _pump(t, BookingScreen(api: FakeBeauty().api, id: '1'));
    expect(find.byKey(const Key('act-reschedule')), findsNothing);
  });

  testWidgets('another specialist of an assigned visit goes with a new time', (t) async {
    final f = FakeBeauty()..appointmentStatus = 'assigned';
    await _pump(t, BookingScreen(api: f.api, id: '1'));
    await _tap(t, find.byKey(const Key('booking-master')));
    await _tap(t, find.byKey(const Key('master-m2')));
    await _tap(t, find.byKey(const Key('master-assign')));
    await _tap(t, find.byKey(const Key('slot-16:00')));
    await _tap(t, find.byKey(const Key('reschedule-apply')));
    final body = f.bodies['POST /partner/appointments/1/reschedule'] as Map;
    expect(body['specialistId'], 'm2');
    expect(f.log.where((l) => l.startsWith('POST /partner/appointments/1/assign')), isEmpty);
  });

  testWidgets('reschedule offers only free slots and sends the chosen one', (t) async {
    final f = FakeBeauty()..appointmentStatus = 'confirmed';
    await _pump(t, BookingScreen(api: f.api, id: '1'));
    await _tap(t, find.byKey(const Key('act-reschedule')));
    expect(find.byKey(const Key('slot-17:00')), findsNothing);
    await _tap(t, find.byKey(const Key('slot-16:00')));
    await _tap(t, find.byKey(const Key('reschedule-apply')));
    final body = f.bodies['POST /partner/appointments/1/reschedule'] as Map;
    expect(body['slotStart'], FakeBeauty.at(0, 16));
    expect(body['specialistId'], 'm1', reason: 'the visit keeps its specialist');
  });

  testWidgets('a completed visit confirms the received amount or rejects with a reason', (t) async {
    final f = FakeBeauty();
    await _pump(t, BookingScreen(api: f.api, id: '4'));
    expect(find.byType(TextField), findsNothing, reason: 'the server takes only the amount of the payment');
    expect(find.text('Комиссия ZANGAR'), findsOneWidget);
    expect(find.text('0%'), findsOneWidget);
    await t.scrollUntilVisible(find.textContaining('Очень понравилось'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.textContaining('Очень понравилось'), findsOneWidget);
    await _tap(t, find.byKey(const Key('payment-reject')));
    await t.enterText(find.byKey(const Key('prompt-field')), 'Деньги не пришли');
    await t.pump();
    await _tap(t, find.byKey(const Key('prompt-ok')));
    expect(f.bodies['POST /partner/appointments/4/payment/reject'], {'reason': 'Деньги не пришли'});
    await _tap(t, find.byKey(const Key('payment-confirm')));
    expect(f.bodies['POST /partner/appointments/4/payment/confirm'], {'amountTenge': 12000});
  });

  testWidgets('editing a service keeps its Kazakh text and drops Russian fallbacks', (t) async {
    final f = FakeBeauty();
    await _pump(t, _shell(f));
    await _tap(t, find.byKey(const Key('beauty-tab-more')));
    await _tap(t, find.byKey(const Key('more-services')));
    await _tap(t, find.byKey(const Key('service-s1')));
    await _tap(t, find.byKey(const Key('save-service')));
    final body = f.bodies['PUT /partner/services/s1'] as Map;
    expect(body['titleKk'], 'Шаш қию');
    expect(body['titleEn'], isNull);
    expect(body['priceType'], 'from');
    expect(body['priceFromTenge'], 9000);
  });

  testWidgets('a hidden service warns that translations cannot be read; a new one is validated', (t) async {
    final f = FakeBeauty()..refusals['GET /catalog/services/s1'] = (404, 'service_not_found');
    await _pump(t, ServiceEditor(api: f.api, service: (await f.api.services()).first));
    expect(find.textContaining('Переводы скрытой'), findsWidgets);
    await _pump(t, ServiceEditor(key: UniqueKey(), api: f.api));
    await _tap(t, find.byKey(const Key('save-service')));
    expect(f.log.where((l) => l.startsWith('POST')), isEmpty);
    expect(find.text('Обязательное поле'), findsOneWidget);
  });

  testWidgets('team: invite code, availability and time off conflict', (t) async {
    final f = FakeBeauty();
    await _pump(t, SpecialistScreen(api: f.api, id: 'm3'));
    await _tap(t, find.byKey(const Key('make-invite')));
    expect(find.text('ZB-4821-KM'), findsOneWidget);
    Navigator.of(t.element(find.byKey(const Key('invite-code')))).pop();
    await t.pumpAndSettle();
    await _tap(t, find.byKey(const Key('available')));
    expect(f.bodies['PUT /partner/specialists/m3/availability'], {'available': true});
    f.refusals['POST /partner/specialists/m3/time-off'] = (409, 'has_active_bookings');
    await _tap(t, find.byKey(const Key('time-off')));
    await _tap(t, find.byKey(const Key('add-time-off')));
    await _tap(t, find.byKey(const Key('save-time-off')));
    expect(find.textContaining('записи мастера'), findsOneWidget);
  });

  testWidgets('salon, hours and reviews save and read the real endpoints', (t) async {
    final f = FakeBeauty();
    await _pump(t, _shell(f));
    await _tap(t, find.byKey(const Key('beauty-tab-more')));
    expect(find.byKey(const Key('switch-workspace')), findsNothing, reason: 'no other domain');
    await _tap(t, find.byKey(const Key('more-salon')));
    await _tap(t, find.byKey(const Key('save-salon')));
    expect(f.bodies['PUT /partner/me'], {'name': 'Салон «Лаванда»', 'addressText': 'пр. Абая, 10', 'latitude': 43.2, 'longitude': 76.9});
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    Navigator.of(t.element(find.byKey(const Key('save-salon')))).pop();
    await t.pumpAndSettle();
    await _tap(t, find.byKey(const Key('more-hours')));
    await _tap(t, find.byKey(const Key('day-switch-1')));
    await _tap(t, find.byKey(const Key('save-hours')));
    final days = (f.bodies['PUT /partner/schedule'] as Map)['days'] as List;
    expect(days.length, 5);
    Navigator.of(t.element(find.byKey(const Key('save-hours')))).pop();
    await t.pumpAndSettle();
    await _tap(t, find.byKey(const Key('more-reviews')));
    expect(f.log, contains('GET /partner/reviews?published=true'));
  });

  group('HomeServicesProbe', () {
    OnboardingApi onboarding(int status, String body) =>
        OnboardingApi(baseUrl: 'http://hs', send: (b) async => http.Response(body, status));
    Future<Membership> check(Membership access, OnboardingApi api) async =>
        (await HomeServicesProbe(access: _Fixed(MembershipResult(access)), onboarding: api).check()).membership;

    test('a started onboarding is a member, no application is not, a failure is unknown', () async {
      expect(await check(Membership.member, onboarding(500, '{}')), Membership.member);
      expect(await check(Membership.notMember, onboarding(200, '{"id":"a1","status":"DRAFT"}')), Membership.member);
      expect(await check(Membership.notMember, onboarding(200, '{"status":"DRAFT","id":null}')), Membership.notMember);
      expect(await check(Membership.notMember, onboarding(403, '{"code":"forbidden"}')), Membership.notMember);
      expect(await check(Membership.notMember, onboarding(503, '{}')), Membership.unknown);
      expect(await check(Membership.unknown, onboarding(200, '{"id":"a1"}')), Membership.unknown);
    });
  });

  group('app', () {
    Future<BizAuth> signedIn(WidgetTester t, {BeautyWorkspace? beauty}) async {
      final store = InMemoryStore();
      final session = IdentitySession(
        config: IdentityConfig.forApp(IdentityApp.business, issuer: 'https://idp.test/realms/zangar-dev'),
        store: store,
        browser: _NoBrowser(),
        httpClient: MockClient((r) async => http.Response('{}', 503)),
      );
      await t.runAsync(() => seedSession(store));
      final auth = BizAuth(session: session);
      t.view.physicalSize = const Size(800, 1900);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      await t.pumpWidget(BusinessApp(auth: auth, api: FakeApi(const []), services: FakeServices(), beauty: beauty));
      await t.runAsync(auth.bootstrap);
      await t.pumpAndSettle();
      return auth;
    }

    BeautyWorkspace workspace(Membership hs, Membership beauty) => BeautyWorkspace(
          api: FakeBeauty().api,
          probe: _Fixed(MembershipResult(beauty, name: 'Лаванда')),
          homeServicesProbe: _Fixed(MembershipResult(hs)),
          store: _Memory(),
        );

    testWidgets('without a Beauty URL nothing changes', (t) async {
      await signedIn(t);
      expect(find.byType(BeautyShell), findsNothing);
      expect(find.byKey(const Key('beauty-tab-home')), findsNothing);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(minutes: 2));
    });

    testWidgets('a salon-only owner lands in Beauty without a switcher', (t) async {
      await signedIn(t, beauty: workspace(Membership.notMember, Membership.member));
      expect(find.byType(BeautyShell), findsOneWidget);
      await _tap(t, find.byKey(const Key('beauty-tab-more')));
      expect(find.byKey(const Key('switch-workspace')), findsNothing);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(minutes: 2));
    });

    testWidgets('an owner of both can switch to Beauty from the profile', (t) async {
      await signedIn(t, beauty: workspace(Membership.member, Membership.member));
      expect(find.byType(BeautyShell), findsNothing, reason: 'Home Services is the default');
      await _tap(t, find.byKey(const Key('tab-profile')));
      await t.scrollUntilVisible(find.byKey(const Key('switch-workspace')), 300, scrollable: find.byType(Scrollable).last);
      await _tap(t, find.byKey(const Key('switch-workspace')));
      await _tap(t, find.byKey(const Key('workspace-beauty')));
      await _tap(t, find.byKey(const Key('workspace-apply')));
      expect(find.byType(BeautyShell), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(minutes: 2));
    });
  });
}

class _NoBrowser implements AuthBrowser {
  @override
  Future<Uri?> authorize(Uri url, String scheme) async => null;
}
