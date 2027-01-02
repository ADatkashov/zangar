import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_client/app.dart';
import 'package:zangar_client/auth/auth_controller.dart';
import 'package:zangar_client/shell/splash_screen.dart';
import 'package:zangar_design/zangar_design.dart';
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

/// Scrolls the profile list until the keyed row is built and visible (the list is lazy: a row below
/// the fold has no element for ensureVisible/tap yet).
Future<void> scrollProfileTo(WidgetTester t, String key) async {
  final lists = find.byWidgetPredicate((w) => w is ListView && w.scrollDirection == Axis.vertical);
  final scrollable = find.descendant(of: lists.last, matching: find.byType(Scrollable)).first;
  await t.scrollUntilVisible(find.byKey(Key(key)), 200, scrollable: scrollable);
  await t.pumpAndSettle();
}

/// Guest Mode: a signed-out boot lands on the shell; the phone form opens from the guest profile.
Future<void> openPhoneSignIn(WidgetTester t) async {
  if (find.byKey(const Key('phone-field')).evaluate().isNotEmpty) return;
  await t.tap(find.byKey(const Key('tab-profile')));
  await t.pumpAndSettle();
  final scrollable = find.descendant(of: find.byKey(const Key('guest-profile')), matching: find.byType(Scrollable)).first;
  await t.scrollUntilVisible(find.byKey(const Key('guest-login')), 200, scrollable: scrollable);
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('guest-login')));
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
  testWidgets('first launch is the guest shell; the phone screen inside the app: a phone field and "Получить код", no browser', (t) async {
    final h = await boot(t);
    // Guest Mode: no forced sign-in at launch — the shell (Home tab) is the landing screen.
    expect(find.byKey(const Key('tab-home')), findsOneWidget);
    expect(find.byKey(const Key('phone-field')), findsNothing);
    await openPhoneSignIn(t);
    expect(find.byKey(const Key('phone-field')), findsOneWidget);
    expect(find.text('Получить код'), findsOneWidget);
    expect(find.byKey(const Key('passkey-sign-in')), findsOneWidget);
    expect(find.byKey(const Key('safe-login-note')), findsOneWidget);
    expect(find.byKey(const Key('code-field')), findsNothing);
    expect(h.browser.calls, 0);
  });

  testWidgets('splash shows the brand logo while the session is restoring', (t) async {
    final h = Harness();
    await t.pumpWidget(ZangarApp(controller: h.controller));
    await t.pump();
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.byWidgetPredicate((w) => w is CustomPaint && w.painter is ZangarMarkPainter), findsOneWidget);
  });

  testWidgets('code screen: masked number, resend countdown, wrong code message keeps the attempt, "Изменить номер" goes back', (t) async {
    final h = await boot(t);
    await openPhoneSignIn(t);
    await t.enterText(find.byKey(const Key('phone-field')), '8 701 999 00 01');
    await t.pump();
    await t.tap(find.byKey(const Key('sign-in')));
    await settle(t);

    expect(find.byKey(const Key('code-field')), findsOneWidget);
    expect(find.textContaining('9990'), findsNothing); // the number is masked on screen
    expect(find.byKey(const Key('resend-wait')), findsOneWidget);
    expect(find.byKey(const Key('resend')), findsNothing);

    // 127:102778: «Продолжить» waits for every digit.
    FilledButton confirm() => t.widget(find.byKey(const Key('confirm')));
    await t.enterText(find.byKey(const Key('code-field')), '00000');
    await t.pump();
    expect(confirm().onPressed, isNull);
    await t.enterText(find.byKey(const Key('code-field')), '000000');
    await t.pump();
    await t.tap(find.byKey(const Key('confirm')));
    await settle(t);
    expect(find.text('Неверный код. Проверьте SMS и попробуйте ещё раз.'), findsOneWidget);
    expect(find.byKey(const Key('code-field')), findsOneWidget);

    await t.ensureVisible(find.byKey(const Key('change-phone')));
    await t.tap(find.byKey(const Key('change-phone')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('phone-field')), findsOneWidget);
    expect(h.browser.calls, 0);
  });

  testWidgets('SMS is one editable field and stays usable at 320 dp with large text', (t) async {
    t.view.devicePixelRatio = 2;
    t.view.physicalSize = const Size(640, 1136);
    t.platformDispatcher.textScaleFactorTestValue = 2;
    t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
    final h = await boot(t, locale: const Locale('kk'));
    await openPhoneSignIn(t);
    await t.enterText(find.byKey(const Key('phone-field')), '701 999 00 01');
    await t.pump();
    await t.ensureVisible(find.byKey(const Key('sign-in')));
    await t.tap(find.byKey(const Key('sign-in')));
    await settle(t);
    expect(t.takeException(), isNull);
    expect(find.byType(EditableText), findsOneWidget);

    h.idp.nativeCode = '012345';
    await t.showKeyboard(find.byKey(const Key('code-field')));
    t.testTextInput.enterText('01 23-45');
    await t.pump();
    final field = t.widget<TextField>(find.byKey(const Key('code-field')));
    expect(field.controller!.text, h.idp.nativeCode);
    expect(field.autofillHints, contains(AutofillHints.oneTimeCode));
    await t.ensureVisible(find.byKey(const Key('confirm')));
    await t.tap(find.byKey(const Key('confirm')));
    await settle(t);
    // Sign-in was pushed from the guest profile: success lands back on that tab; Home is one tap away.
    await t.tap(find.byKey(const Key('tab-home')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('super-home')), findsOneWidget);
    expect(h.browser.calls, 0);
  });

  testWidgets('the number must look like a phone number: the field shows the reason and nothing is sent', (t) async {
    final h = await boot(t);
    await openPhoneSignIn(t);
    await t.enterText(find.byKey(const Key('phone-field')), '12');
    await t.pump();
    // an incomplete number keeps the button off; the keyboard action still explains why
    expect(t.widget<FilledButton>(find.byKey(const Key('sign-in'))).onPressed, isNull);
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    expect(find.textContaining('Проверьте номер'), findsOneWidget);
    expect(h.idp.nativeRequests, isEmpty);
  });

  testWidgets('full path: phone -> SMS code -> signed in (no browser) -> restart -> still signed in -> Выйти -> phone screen', (t) async {
    final h = await boot(t);

    await nativeSignIn(t);
    expect(h.browser.calls, 0);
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

    await t.ensureVisible(find.byKey(const Key('menu-settings')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('menu-settings')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('settings-logout')), 200, scrollable: find.descendant(of: find.byKey(const Key('settings')), matching: find.byType(Scrollable)).first);
    await t.ensureVisible(find.byKey(const Key('settings-logout')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('settings-logout')));
    await t.pumpAndSettle();
    // the confirmation asks first: cancelling keeps the session untouched
    expect(find.byKey(const Key('logout-confirm')), findsOneWidget);
    await t.tap(find.byKey(const Key('logout-cancel')));
    await t.pumpAndSettle();
    expect(h.idp.logoutCount, 0);
    expect(h.controller.phase, SignInPhase.signedIn);
    await t.tap(find.byKey(const Key('settings-logout')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('logout-confirm')));
    // The SDK sign-out hops through fake-async microtasks: give it real time to land (like the fallback test).
    for (var i = 0; i < 12; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await t.pump();
    }
    await t.pumpAndSettle();
    expect(find.byKey(const Key('logged-out')), findsOneWidget);
    await t.tap(find.byKey(const Key('logged-out-signin')));
    await settle(t);
    expect(find.byKey(const Key('sign-in')), findsOneWidget);
    expect(h.idp.logoutCount, 1);
  });

  testWidgets('fallback: native sign-in not enabled on the server -> the browser is announced; cancelled: message, "Повторить", "Назад"', (t) async {
    final h = await boot(t);
    h.idp.nativeEnabled = false;
    h.browser.cancel = true;
    await openPhoneSignIn(t);
    await t.enterText(find.byKey(const Key('phone-field')), '701 999 00 01');
    await t.pump();
    await t.tap(find.byKey(const Key('sign-in')));
    // several real-time hops (probe, refused SMS request, probe, browser): the fake-async microtasks need a pump between them
    for (var i = 0; i < 12; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await t.pump();
    }
    await t.pumpAndSettle();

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
    await openPhoneSignIn(t);
    await t.enterText(find.byKey(const Key('phone-field')), '701 999 00 01');
    await t.pump();
    await t.tap(find.byKey(const Key('sign-in')));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Подключение…'), findsOneWidget);

    await t.pump(const Duration(seconds: 5));
    expect(find.text(ColdStartMessages.of('ru', WarmUpPhase.waking)), findsOneWidget);
    expect(find.byKey(const Key('cancel')), findsOneWidget);

    await t.tap(find.byKey(const Key('cancel')));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await t.pump();
    // nothing was sent: back on the phone screen, no SMS requested, no browser
    expect(find.byKey(const Key('phone-field')), findsOneWidget);
    expect(h.idp.nativeRequests, isEmpty);
    expect(h.browser.calls, 0);
    h.idp.probeGate!.complete();
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('English and Kazakh locales render', (t) async {
    await boot(t, locale: const Locale('en'));
    await openPhoneSignIn(t);
    expect(find.text('Get code'), findsOneWidget);
    await boot(t, locale: const Locale('kk'));
    await openPhoneSignIn(t);
    expect(find.text('Код алу'), findsOneWidget);
  });

  testWidgets('profile shows no token, environment or session controls', (t) async {
    await boot(t);
    await nativeSignIn(t);
    await openProfile(t);
    for (final gone in ['refresh', 'refreshed', 'logout']) {
      expect(find.byKey(Key(gone)), findsNothing);
    }
    expect(find.textContaining('Окружение'), findsNothing);
    expect(find.textContaining('access-'), findsNothing);
    expect(find.textContaining('refresh-'), findsNothing);
  });
}
