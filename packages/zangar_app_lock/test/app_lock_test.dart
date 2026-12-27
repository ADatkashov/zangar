import 'dart:async';
import 'dart:convert';

import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_app_lock/testing.dart';
import 'package:zangar_app_lock/zangar_app_lock.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_identity/zangar_identity.dart';

const _text = BiometricPromptText(reason: 'r', title: 't', cancel: 'c');

class Harness {
  Harness({this.status = 200});
  int status;
  final store = InMemoryStore();
  final bio = FakeBiometrics();
  final requests = <String>[];
  DateTime now = DateTime.utc(2026, 1, 1);
  late final session = IdentitySession(
    config: IdentityConfig.forApp(IdentityApp.client, issuer: 'https://id.example/realms/z'),
    store: store,
    browser: _NoBrowser(),
    httpClient: MockClient((r) async {
      requests.add(r.url.path);
      if (status != 200) return http.Response('{}', status);
      return http.Response(json.encode({'access_token': fakeAccessToken('u1'), 'refresh_token': 'next', 'expires_in': 60}), 200);
    }),
  );
  late final lock = AppLock(session: session, store: store, biometrics: bio, now: () => now);

  Future<void> signedIn([String sub = 'u1']) => seedSession(store, sub: sub);
  Future<void> lockOn([String sub = 'u1']) => seedAppLock(store, sub: sub);
  /// What `main.dart` and the app's bootstrap do: the lock first, then the session is restored.
  Future<void> start() async {
    await lock.start();
    if (!lock.locked) await session.restore();
  }

  Future<String?> get setting => store.read('zangar.applock');
  Future<String?> get tokens => store.read('zangar.identity.session');
}

class _NoBrowser implements AuthBrowser {
  @override
  Future<Uri?> authorize(Uri url, String callbackScheme) async => null;
}

Future<void> _settle() => Future<void>.delayed(const Duration(milliseconds: 10));

void main() {
  group('controller', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    test('a stored session with the lock on starts locked and opens after the fingerprint', () async {
      final h = Harness();
      await h.signedIn();
      await h.lockOn();
      await h.start();
      expect(h.lock.locked, isTrue);
      var released = false;
      unawaited(h.lock.whenUnlocked().then((_) => released = true));
      await _settle();
      expect(released, isFalse, reason: 'the app must not use the session before the check');
      expect(h.requests, isEmpty);

      await h.lock.unlock(_text);
      await _settle();
      expect(h.lock.locked, isFalse);
      expect(released, isTrue);
      expect(h.requests.single, endsWith('/token'), reason: 'the server is asked whether the session is still valid');
    });

    test('without the lock or without a session nothing is locked', () async {
      final off = Harness();
      await off.signedIn();
      await off.start();
      expect(off.lock.locked, isFalse);

      final out = Harness();
      await out.lockOn();
      await out.start();
      expect(out.lock.locked, isFalse);
      expect(await out.setting, isNull);
    });

    test('the lock of another account is forgotten', () async {
      final h = Harness();
      await h.signedIn('u2');
      await h.lockOn('u1');
      await h.start();
      expect(h.lock.locked, isFalse);
      expect(h.lock.enabled, isFalse);
      expect(await h.setting, isNull);
    });

    test('cancel, wrong finger, lockout and unavailable keep the app locked', () async {
      final h = Harness();
      await h.signedIn();
      await h.lockOn();
      await h.start();
      for (final (result, problem) in [
        (BiometricResult.cancelled, LockProblem.cancelled),
        (BiometricResult.failed, LockProblem.failed),
        (BiometricResult.lockedOut, LockProblem.lockedOut),
        (BiometricResult.unavailable, LockProblem.unavailable),
      ]) {
        h.bio.result = result;
        await h.lock.unlock(_text);
        expect(h.lock.locked, isTrue, reason: '$result');
        expect(h.lock.problem, problem);
      }
      expect(await h.tokens, isNotNull);
    });

    test('a changed enrolment never opens the app, even with a recognised finger', () async {
      final h = Harness();
      await h.signedIn();
      await h.lockOn();
      h.bio.enrolment = false;
      await h.start();
      await h.lock.unlock(_text);
      expect(h.lock.locked, isTrue);
      expect(h.lock.problem, LockProblem.changed);
      expect(h.bio.prompts, 0);
    });

    test('an unreadable setting needs a full sign-in', () async {
      final h = Harness();
      await h.signedIn();
      await h.store.write('zangar.applock', 'nonsense');
      h.bio.enrolment = false;
      await h.start();
      expect(h.lock.locked, isTrue);
    });

    test('a session revoked while the app was closed signs out and drops the lock', () async {
      final h = Harness(status: 400);
      await h.signedIn();
      await h.lockOn();
      await h.start();
      await h.lock.unlock(_text);
      await _settle();
      expect(await h.tokens, isNull);
      expect(await h.setting, isNull);
      expect(h.lock.enabled, isFalse);
    });

    test('a network failure after unlocking keeps the session and the lock', () async {
      final h = Harness(status: 503);
      await h.signedIn();
      await h.lockOn();
      await h.start();
      await h.lock.unlock(_text);
      await _settle();
      expect(await h.tokens, isNotNull);
      expect(h.lock.enabled, isTrue);
    });

    test('full sign-out forgets the lock; signing in another way stays covered until it has finished', () async {
      final h = Harness();
      await h.signedIn();
      await h.lockOn();
      await h.start();
      final server = Completer<void>();
      final done = h.lock.signOutInstead(() async {
        await h.session.logout();
        await server.future;
      });
      await _settle();
      expect(h.lock.locked, isTrue);
      server.complete();
      await done;
      expect(h.lock.locked, isFalse);
      expect(h.lock.enabled, isFalse);
      expect(await h.setting, isNull);
      expect(await h.tokens, isNull);
    });

    test('a failed sign-out leaves the app locked', () async {
      final h = Harness();
      await h.signedIn();
      await h.lockOn();
      await h.start();
      await expectLater(h.lock.signOutInstead(() async => throw StateError('offline')), throwsStateError);
      expect(h.lock.locked, isTrue);
      expect(await h.setting, isNotNull);
    });

    test('enable and disable both ask for the fingerprint', () async {
      final h = Harness();
      await h.signedIn();
      await h.start();
      h.bio.result = BiometricResult.cancelled;
      expect(await h.lock.enable(_text), LockProblem.cancelled);
      expect(await h.setting, isNull);
      h.bio.result = BiometricResult.success;
      expect(await h.lock.enable(_text), isNull);
      expect(json.decode((await h.setting)!), {'sub': 'u1', 'marker': 'marker'});
      h.bio.result = BiometricResult.failed;
      expect(await h.lock.disable(_text), LockProblem.failed);
      expect(h.lock.enabled, isTrue);
      h.bio.result = BiometricResult.success;
      expect(await h.lock.disable(_text), isNull);
      expect(await h.setting, isNull);
    });

    test('it locks again after a long absence, and at once when the enrolment changed', () async {
      final h = Harness();
      await h.signedIn();
      await h.lockOn();
      await h.start();
      await h.lock.unlock(_text);

      Future<void> away(Duration d) async {
        h.lock.didChangeAppLifecycleState(AppLifecycleState.paused);
        h.now = h.now.add(d);
        h.lock.didChangeAppLifecycleState(AppLifecycleState.resumed);
        await _settle();
      }

      await away(const Duration(seconds: 30));
      expect(h.lock.locked, isFalse);
      await away(const Duration(minutes: 3));
      expect(h.lock.locked, isTrue);
      await h.lock.unlock(_text);
      expect(h.lock.locked, isFalse);
      h.bio.enrolment = false;
      await away(const Duration(seconds: 5));
      expect(h.lock.locked, isTrue);
      expect(h.lock.problem, LockProblem.changed);
    });

    test('the offer is made once per account until declined', () async {
      final h = Harness();
      await h.signedIn();
      await h.start();
      expect(await h.lock.shouldOffer(), isTrue);
      h.bio.isAvailable = false;
      expect(await h.lock.shouldOffer(), isFalse);
      h.bio.isAvailable = true;
      await h.lock.decline();
      expect(await h.lock.shouldOffer(), isFalse);
    });
  });

  group('screens', () {
    Widget app(Harness h, GlobalKey<NavigatorState> nav, {String lang = 'ru', Brightness brightness = Brightness.light, Widget? home}) => MaterialApp(
          navigatorKey: nav,
          theme: brightness == Brightness.light ? zangarLightTheme() : zangarDarkTheme(),
          locale: Locale(lang),
          supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
          localizationsDelegates: const [...GlobalMaterialLocalizations.delegates, ...GlobalCupertinoLocalizations.delegates],
          builder: (context, child) => AppLockGate(lock: h.lock, navigator: nav, signOut: h.session.logout, child: child!),
          home: home ?? const Scaffold(body: Text('private')),
        );

    testWidgets('the lock covers the app, prompts once and opens on success', (tester) async {
      final h = Harness();
      h.bio.result = BiometricResult.cancelled;
      await tester.runAsync(() async {
        await h.signedIn();
        await h.lockOn();
        await h.start();
      });
      await tester.pumpWidget(app(h, GlobalKey<NavigatorState>()));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('app-lock')), findsOneWidget);
      expect(find.text('private'), findsNothing);
      expect(h.bio.prompts, 1);
      expect(find.text('Подтверждение отменено.'), findsOneWidget);
      h.bio.result = BiometricResult.success;
      await tester.tap(find.byKey(const Key('app-lock-unlock')));
      await tester.pumpAndSettle();
      expect(find.text('private'), findsOneWidget);
      expect(find.byKey(const Key('app-lock')), findsNothing);
    });

    testWidgets('"sign in another way" signs out', (tester) async {
      final h = Harness();
      h.bio.result = BiometricResult.cancelled;
      await tester.runAsync(() async {
        await h.signedIn();
        await h.lockOn();
        await h.start();
      });
      await tester.pumpWidget(app(h, GlobalKey<NavigatorState>()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('app-lock-other-way')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('app-lock')), findsNothing);
      expect(await h.tokens, isNull);
      expect(await h.setting, isNull);
    });

    testWidgets('the offer turns the lock on, and "not now" is remembered', (tester) async {
      for (final accept in [true, false]) {
        final h = Harness();
        final nav = GlobalKey<NavigatorState>();
        await tester.runAsync(() async {
          await h.signedIn();
          await h.start();
        });
        await tester.pumpWidget(app(h, nav));
        var closed = false;
        unawaited(maybeOfferAppLock(h.lock, nav).then((_) => closed = true));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('app-lock-offer')), findsOneWidget);
        await tester.tap(find.byKey(Key(accept ? 'app-lock-offer-enable' : 'app-lock-offer-skip')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('app-lock-offer')), findsNothing);
        expect(closed, isTrue, reason: 'the passkey offer waits for this screen');
        expect(h.lock.enabled, accept);
        expect(await h.lock.shouldOffer(), isFalse);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('the offer closes when the session ends', (tester) async {
      final h = Harness();
      final nav = GlobalKey<NavigatorState>();
      await tester.runAsync(() async {
        await h.signedIn();
        await h.start();
      });
      await tester.pumpWidget(app(h, nav));
      var closed = false;
      unawaited(maybeOfferAppLock(h.lock, nav).then((_) => closed = true));
      await tester.pumpAndSettle();
      await tester.runAsync(() => h.session.logout());
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('app-lock-offer')), findsNothing);
      expect(closed, isTrue);
    });

    testWidgets('the setting switches the lock and explains a device without biometrics', (tester) async {
      final h = Harness();
      await tester.runAsync(() async {
        await h.signedIn();
        await h.start();
      });
      await tester.pumpWidget(app(h, GlobalKey<NavigatorState>(), home: const Scaffold(body: AppLockSetting())));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('app-lock-switch')));
      await tester.pumpAndSettle();
      expect(h.lock.enabled, isTrue);
      await tester.tap(find.byKey(const Key('app-lock-switch')));
      await tester.pumpAndSettle();
      expect(h.lock.enabled, isFalse);

      h.bio.isAvailable = false;
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(app(h, GlobalKey<NavigatorState>(), home: const Scaffold(body: AppLockSetting())));
      await tester.pumpAndSettle();
      expect(tester.widget<Switch>(find.byKey(const Key('app-lock-switch'))).onChanged, isNull);
      expect(find.text('Добавьте отпечаток пальца или Face ID в настройках телефона.'), findsOneWidget);
    });

    testWidgets('lock, offer and setting fit 320 dp with 200% text in RU, KK, EN, light and dark', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      for (final lang in ['ru', 'kk', 'en']) {
        for (final brightness in Brightness.values) {
          final h = Harness();
          h.bio.enrolment = false;
          await tester.runAsync(() async {
            await h.signedIn();
            await h.lockOn();
            await h.start();
          });
          final nav = GlobalKey<NavigatorState>();
          await tester.pumpWidget(app(h, nav, lang: lang, brightness: brightness));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'changed $lang $brightness');
          h.bio.enrolment = true;
          h.bio.result = BiometricResult.lockedOut;
          await tester.pumpWidget(const SizedBox());
          final b = Harness();
          b.bio.result = BiometricResult.lockedOut;
          await tester.runAsync(() async {
            await b.signedIn();
            await b.lockOn();
            await b.start();
          });
          await tester.pumpWidget(app(b, nav, lang: lang, brightness: brightness));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'locked $lang $brightness');
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(app(Harness(), nav, lang: lang, brightness: brightness, home: const Scaffold(body: AppLockSetting())));
          unawaited(nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => AppLockOfferScreen(lock: h.lock))));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'offer $lang $brightness');
          await tester.pumpWidget(const SizedBox());
        }
      }
    });
  });
}
