import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/booking/http_backend.dart' show BookingApiException, HttpBackend;
import 'package:zangar_client/security/security_api.dart';
import 'package:zangar_client/security/security_controller.dart';
import 'package:zangar_client/security/security_screen.dart';
import 'package:zangar_client/ui/theme.dart';
import 'package:zangar_phone_signin/zangar_phone_signin.dart';

import 'booking_test.dart' show FakeBackend, electrician, pause, signedIn;
import 'support_test.dart' show FakeSupport;
import 'package:zangar_client/shell/support_center.dart';

import 'denied_backend.dart';

class FakeSecurityApi implements SecurityApi {
  List<SecuritySession> sessionList = const [];
  List<SecurityCredential> credentialList = const [];
  final terminated = <String>[];
  final removedCredentials = <String>[];
  bool othersTerminated = false;
  Object? loadError;
  bool unavailable = false;

  Object? _gate() => unavailable ? const BookingApiException(503, 'identity_admin_not_configured') : loadError;

  @override
  Future<List<SecuritySession>> sessions() async {
    final e = _gate();
    if (e != null) throw e;
    return List.of(sessionList);
  }

  @override
  Future<void> deleteSession(String sessionId) async {
    final e = _gate();
    if (e != null) throw e;
    terminated.add(sessionId);
    sessionList = sessionList.where((s) => s.id != sessionId).toList();
  }

  @override
  Future<void> deleteOtherSessions() async {
    final e = _gate();
    if (e != null) throw e;
    othersTerminated = true;
    sessionList = sessionList.where((s) => s.current).toList();
  }

  @override
  Future<List<SecurityCredential>> credentials() async {
    final e = _gate();
    if (e != null) throw e;
    return List.of(credentialList);
  }

  @override
  Future<void> deleteCredential(String credentialId) async {
    final e = _gate();
    if (e != null) throw e;
    removedCredentials.add(credentialId);
    credentialList = credentialList.where((c) => c.id != credentialId).toList();
  }
}

/// Identity passkeys as the security screen sees them; a load error of [api] applies here too.
class FakePasskeys implements Passkeys {
  FakePasskeys([this.api]);
  final FakeSecurityApi? api;
  final keys = <Passkey>[];
  bool canHold = true;
  PasskeyRegistration next = PasskeyRegistration.registered;
  int added = 0;

  @override
  Future<bool> supported() async => canHold;
  @override
  Future<List<Passkey>> list() async {
    if (api?.loadError case final e?) throw e;
    return [
      ...keys,
      for (final c in api?.credentialList ?? const <SecurityCredential>[])
        if (c.isPasskey) Passkey(id: c.id, label: c.label ?? ''),
    ];
  }

  @override
  Future<PasskeyRegistration> add() async {
    added++;
    if (next == PasskeyRegistration.registered) keys.add(Passkey(id: 'new-$added', label: 'iPhone'));
    return next;
  }

  @override
  Future<bool> remove(String id) async {
    keys.removeWhere((k) => k.id == id);
    await api?.deleteCredential(id);
    return true;
  }

  @override
  Future<bool> shouldOffer() async => false;
  @override
  Future<void> markOffered() async {}
  @override
  Stream<void> get signedOut => const Stream.empty();
}

final _current = SecuritySession(id: '11111111-1111-4111-8111-111111111111', ipAddress: '1.2.3.4', startedAt: DateTime(2026, 12, 12, 10), lastAccessAt: DateTime(2026, 12, 12, 11), clients: const ['zangar-client'], current: true);
final _other = SecuritySession(id: '22222222-2222-4222-8222-222222222222', ipAddress: '5.6.7.8', startedAt: DateTime(2026, 12, 11, 10), lastAccessAt: DateTime(2026, 12, 11, 11), clients: const ['zangar-client'], current: false);
const _passwordCred = SecurityCredential(id: '33333333-3333-4333-8333-333333333333', type: 'password');
const _passkeyCred = SecurityCredential(id: '44444444-4444-4444-8444-444444444444', type: 'webauthn-passwordless', label: 'Pixel');

void main() {
  group('SecurityController', () {
    test('load maps sessions and credentials; terminate-others keeps the current one', () async {
      final api = FakeSecurityApi()
        ..sessionList = [_current, _other]
        ..credentialList = [_passwordCred, _passkeyCred];
      final ctl = SecurityController(api);
      await ctl.load();
      expect(ctl.sessions, hasLength(2));
      expect(ctl.hasPasskey, isTrue);
      expect(await ctl.terminateOthers(), isTrue);
      expect(api.othersTerminated, isTrue);
      expect(ctl.sessions.single.current, isTrue);
      expect(await ctl.removeCredential(_passkeyCred.id), isTrue);
      expect(ctl.hasPasskey, isFalse);
    });

    test('503 identity_admin_not_configured is its own unavailable state, not a failure', () async {
      final ctl = SecurityController(FakeSecurityApi()..unavailable = true);
      await ctl.load();
      expect(ctl.unavailable, isTrue);
      expect(ctl.failed, isFalse);
    });

    test('a generic load failure is an error state with retry', () async {
      final api = FakeSecurityApi()..loadError = Exception('offline');
      final ctl = SecurityController(api);
      await ctl.load();
      expect(ctl.failed, isTrue);
      expect(ctl.unavailable, isFalse);
      api.loadError = null;
      api.sessionList = [_current];
      await ctl.load();
      expect(ctl.failed, isFalse);
      expect(ctl.sessions, hasLength(1));
    });
  });

  group('HttpBackend security wire format', () {
    for (final status in [401, 403]) {
      test('security reads and deletes propagate HTTP $status', () async {
        final (api, denied) = deniedBackend(status);
        await expectLater(api.sessions(), denied);
        await expectLater(api.credentials(), denied);
        await expectLater(api.deleteSession(_other.id), denied);
        await expectLater(api.deleteOtherSessions(), denied);
        await expectLater(api.deleteCredential(_passkeyCred.id), denied);
      });
    }

    test('paths for sessions list/terminate and credentials list/remove', () async {
      final seen = <String>[];
      Future<http.Response> send(http.BaseRequest Function() build) async {
        final r = build();
        seen.add('${r.method} ${r.url.path}');
        if (r.url.path.endsWith('/sessions') && r.method == 'GET') {
          return http.Response(jsonEncode([
            {'id': _current.id, 'ipAddress': '1.2.3.4', 'startedAt': '2026-12-12T10:00:00Z', 'lastAccessAt': null, 'clients': {'7035d995-59ba-4210-8aa8-29018547b296': 'zangar-client'}, 'current': true},
          ]), 200, headers: {'content-type': 'application/json'});
        }
        if (r.url.path.endsWith('/credentials') && r.method == 'GET') {
          return http.Response(jsonEncode([
            {'id': _passkeyCred.id, 'type': 'webauthn-passwordless', 'label': 'Pixel', 'createdAt': '2026-12-02T10:00:00Z'},
          ]), 200, headers: {'content-type': 'application/json'});
        }
        return http.Response('', 204);
      }

      final api = HttpBackend(baseUrl: 'https://x.test', send: send);
      final sessions = await api.sessions();
      expect(sessions.single.current, isTrue);
      expect(sessions.single.clients, ['zangar-client']);
      expect(appNames(sessions.single.clients), ['ZANGAR']);
      expect(appNames(['account-console']), isEmpty);
      expect(sessions.single.startedAt, DateTime.utc(2026, 12, 12, 10).toLocal());
      await api.deleteOtherSessions();
      await api.deleteSession(_other.id);
      final creds = await api.credentials();
      expect(creds.single.isPasskey, isTrue);
      await api.deleteCredential(_passkeyCred.id);
      expect(seen, [
        'GET /api/v1/me/security/sessions',
        'DELETE /api/v1/me/security/sessions',
        'DELETE /api/v1/me/security/sessions/${_other.id}',
        'GET /api/v1/me/security/credentials',
        'DELETE /api/v1/me/security/credentials/${_passkeyCred.id}',
      ]);
    });
  });

  group('SecurityScreen', () {
    Future<void> pumpScreen(WidgetTester t, SecurityApi api, {SecuritySection section = SecuritySection.hub}) async {
      t.view.physicalSize = const Size(400, 1100) * 2;
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      t.platformDispatcher.localesTestValue = [const Locale('ru')];
      addTearDown(t.platformDispatcher.clearLocalesTestValue);
      await t.pumpWidget(
        MaterialApp(
          theme: zangarLightTheme(),
          locale: const Locale('ru'),
          supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (context, child) => PasskeyScope(passkeys: FakePasskeys(api as FakeSecurityApi), child: child!),
          home: SecurityScreen(api: api, section: section),
        ),
      );
      await t.pumpAndSettle();
    }

    testWidgets('sign-in methods and devices render; terminate others asks and acts', (t) async {
      final api = FakeSecurityApi()
        ..sessionList = [_current, _other]
        ..credentialList = [_passwordCred, _passkeyCred];
      await pumpScreen(t, api, section: SecuritySection.signIn);
      expect(find.byKey(const Key('security-screen')), findsOneWidget);
      expect(find.text('Телефон (SMS-код)'), findsOneWidget);
      expect(find.text('Pixel'), findsOneWidget);
      await pumpScreen(t, api, section: SecuritySection.devices);
      expect(find.text('Android · сейчас'), findsOneWidget);
      expect(find.text('ZANGAR · 5.6.7.8'), findsOneWidget);

      await t.tap(find.byKey(const Key('security-terminate-others')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('security-confirm')), findsOneWidget);
      await t.tap(find.byKey(const Key('security-confirm')));
      await t.pumpAndSettle();
      expect(api.othersTerminated, isTrue);
      expect(find.text('ZANGAR · 5.6.7.8'), findsNothing);
      expect(find.text('Android · сейчас'), findsOneWidget);
    });

    testWidgets('passkeys page adds through Identity, says cancel, and removes after confirmation', (t) async {
      final passkeys = FakePasskeys();
      t.view.physicalSize = const Size(400, 1100) * 2;
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      Future<void> pump() => t.pumpWidget(MaterialApp(
            theme: zangarLightTheme(),
            locale: const Locale('ru'),
            supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            builder: (context, child) => PasskeyScope(passkeys: passkeys, child: child!),
            home: SecurityScreen(api: FakeSecurityApi(), section: SecuritySection.passkeys),
          ));
      await pump();
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('security-add-passkey')));
      await t.pumpAndSettle();
      expect(find.text('iPhone'), findsOneWidget);
      expect(find.text('Passkey добавлен'), findsOneWidget);
      passkeys.next = PasskeyRegistration.cancelled;
      await t.tap(find.byKey(const Key('security-add-passkey')));
      await t.pumpAndSettle();
      expect(find.text('Настройка отменена'), findsOneWidget);
      await t.tap(find.byKey(const Key('security-remove-passkey-new-1')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('security-confirm')));
      await t.pumpAndSettle();
      expect(passkeys.keys, isEmpty);

      passkeys.canHold = false;
      await t.pumpWidget(const SizedBox());
      await pump();
      await t.pumpAndSettle();
      expect(find.byKey(const Key('security-add-passkey')), findsNothing);
      expect(find.byKey(const Key('security-passkey-unsupported')), findsOneWidget);
    });

    testWidgets('hub lists the sign-in methods and the active devices', (t) async {
      final older = SecuritySession(id: '55555555-5555-4555-8555-555555555555', ipAddress: '9.9.9.9', lastAccessAt: DateTime(2026, 12, 1), clients: const ['zangar-pro'], current: false);
      final api = FakeSecurityApi()..sessionList = [older, _other, _current];
      await pumpScreen(t, api);
      expect(find.byKey(const Key('security-hub')), findsOneWidget);
      // This phone first, then the most recently active.
      final tops = [for (final s in [_current, _other, older]) t.getTopLeft(find.byKey(Key('security-session-${s.id}'))).dy];
      expect(tops, orderedEquals([...tops]..sort()));
      expect(find.text('Вход'), findsOneWidget);
      expect(find.byKey(const Key('security-row-passkeys')), findsOneWidget);
      expect(find.text('Активные устройства'), findsOneWidget);
      expect(find.text('ZANGAR · 5.6.7.8'), findsOneWidget);
    });

    testWidgets('unprovisioned seam shows the honest unavailable state', (t) async {
      await pumpScreen(t, FakeSecurityApi()..unavailable = true, section: SecuritySection.devices);
      expect(find.byKey(const Key('security-unavailable')), findsOneWidget);
      expect(find.textContaining('пока не настроено'), findsOneWidget);
    });

    testWidgets('settings open security (honest error state without a SecurityApi backend)', (t) async {
      await signedIn(t, FakeBackend(services: [electrician]), openServices: false, support: SupportCenter(remote: FakeSupport()), size: const Size(400, 1100));
      await t.tap(find.byKey(const Key('tab-profile')));
      await pause(t);
      await t.tap(find.byKey(const Key('menu-settings')));
      await pause(t);
      await t.tap(find.byKey(const Key('settings-security')));
      await pause(t);
      expect(find.byKey(const Key('security-hub')), findsOneWidget);
      expect(find.byKey(const Key('security-error')), findsOneWidget);
    });
  });
}
