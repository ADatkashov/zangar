import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_client/app.dart';
import 'package:zangar_client/auth/auth_controller.dart';
import 'package:zangar_identity/zangar_identity.dart';

import 'support.dart';

/// The SDK's futures (MockClient, store) complete in real time, not in the fake-async clock: let them run, then settle the UI.
Future<void> settle(WidgetTester t) async {
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
  await t.pumpAndSettle();
}

Future<void> openProfile(WidgetTester t) async {
  await t.tap(find.byKey(const Key('tab-profile')));
  await t.pumpAndSettle();
}

Future<Harness> boot(WidgetTester t, {ColdStartPolicy? policy, Locale? locale}) async {
  final h = Harness(policy: policy);
  t.platformDispatcher.localesTestValue = [locale ?? const Locale('ru')];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  await t.pumpWidget(ZangarApp(controller: h.controller));
  await h.controller.bootstrap();
  await t.pumpAndSettle();
  return h;
}

void main() {
  testWidgets('first launch shows the sign-in screen with a single "Войти" button and no phone field', (t) async {
    await boot(t);
    expect(find.text('Войти'), findsOneWidget);
    expect(find.byType(TextField), findsNothing); // phone/SMS form lives on the Keycloak page, not here
  });

  testWidgets('full path: Войти -> browser -> signed in -> restart -> still signed in -> Выйти -> sign-in screen', (t) async {
    final h = await boot(t);
    h.browser.autoComplete = false;

    await t.tap(find.byKey(const Key('sign-in')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 10));
    expect(find.byKey(const Key('status')), findsOneWidget);
    expect(find.textContaining('Завершите вход в браузере'), findsOneWidget);

    h.browser.pending!.complete(h.browser.callbackFor(h.browser.lastUrl!));
    await settle(t);
    // signed in: the Home tab shows; the session card lives in Profile
    expect(find.byKey(const Key('tab-home')), findsOneWidget);
    await openProfile(t);
    expect(find.byKey(const Key('signed-in')), findsOneWidget);

    // cold start: new SDK session + controller + widget tree over the same Keystore
    h.rebuild();
    await t.pumpWidget(ZangarApp(controller: h.controller));
    await h.controller.bootstrap();
    await t.pumpAndSettle();
    await openProfile(t);
    expect(find.byKey(const Key('signed-in')), findsOneWidget);

    await t.tap(find.byKey(const Key('logout')));
    await settle(t);
    expect(find.byKey(const Key('sign-in')), findsOneWidget);
    expect(h.idp.logoutCount, 1);
  });

  testWidgets('browser cancelled: message, "Повторить" and "Назад"; no automatic retry', (t) async {
    final h = await boot(t);
    h.browser.cancel = true;
    await t.tap(find.byKey(const Key('sign-in')));
    await settle(t);

    expect(find.text('Вход отменён'), findsOneWidget);
    expect(find.byKey(const Key('retry')), findsOneWidget);
    expect(h.browser.calls, 1);

    await t.tap(find.byKey(const Key('back')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('sign-in')), findsOneWidget);
    expect(h.browser.calls, 1);
  });

  testWidgets('slow Render wake-up: SDK waking text appears, Cancel is offered and works', (t) async {
    final h = await boot(t, policy: const ColdStartPolicy(wakingAfter: Duration(seconds: 4)));
    h.idp.probeGate = Completer<void>();

    await t.tap(find.byKey(const Key('sign-in')));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Подключение…'), findsOneWidget);

    await t.pump(const Duration(seconds: 5));
    expect(find.text(ColdStartMessages.of('ru', WarmUpPhase.waking)), findsOneWidget);
    expect(find.byKey(const Key('cancel')), findsOneWidget);

    await t.tap(find.byKey(const Key('cancel')));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await t.pump();
    expect(find.text('Вход отменён'), findsOneWidget);
    expect(h.browser.calls, 0);
    h.idp.probeGate!.complete();
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('English and Kazakh locales render', (t) async {
    await boot(t, locale: const Locale('en'));
    expect(find.text('Sign in'), findsOneWidget);
    await boot(t, locale: const Locale('kk'));
    expect(find.text('Кіру'), findsOneWidget);
  });

  testWidgets('home screen shows no token or personal data; refresh keeps working', (t) async {
    final h = await boot(t);
    await t.tap(find.byKey(const Key('sign-in')));
    await settle(t);
    await openProfile(t);
    await t.tap(find.byKey(const Key('refresh')));
    await settle(t);
    expect(find.byKey(const Key('refreshed')), findsOneWidget);
    expect(find.textContaining('access-'), findsNothing);
    expect(find.textContaining('refresh-'), findsNothing);
    expect(h.controller.phase, SignInPhase.signedIn);
  });
}
