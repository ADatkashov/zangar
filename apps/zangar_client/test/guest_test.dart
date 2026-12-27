import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/app.dart';
import 'package:zangar_client/auth/auth_controller.dart';

import 'booking_test.dart' show FakeBackend, electrician, pause;
import 'orders_fakes.dart';
import 'support.dart' show Harness, nativeSignIn;

/// Boots the app with an empty store: no session, so Guest Mode must land on the shell, not sign-in.
Future<Harness> bootGuest(WidgetTester t) async {
  final h = Harness();
  t.view.physicalSize = const Size(400, 1000) * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.localesTestValue = [const Locale('ru')];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  await t.pumpWidget(ZangarApp(
    controller: h.controller,
    catalog: FakeBackend(services: [electrician]),
    api: FakeBackend(services: [electrician]),
    orders: FakeOrdersApi([]),
    ordersPoll: Duration.zero,
  ));
  await h.controller.bootstrap();
  await t.pumpAndSettle();
  return h;
}

void main() {
  testWidgets('first launch without a session lands on the guest shell, not the sign-in form', (t) async {
    final h = await bootGuest(t);
    expect(h.controller.phase, SignInPhase.signedOut);
    expect(find.byKey(const Key('tab-home')), findsOneWidget);
    expect(find.byKey(const Key('sign-in')), findsNothing);
    expect(find.byKey(const Key('super-home')), findsOneWidget);
  });

  testWidgets('guest profile shows the invitation; its button opens sign-in on demand', (t) async {
    await bootGuest(t);
    await t.tap(find.byKey(const Key('tab-profile')));
    await pause(t);
    expect(find.byKey(const Key('guest-profile')), findsOneWidget);
    expect(find.byKey(const Key('guest-title')), findsOneWidget);
    expect(find.text('Войдите в аккаунт'), findsOneWidget);
    await t.tap(find.byKey(const Key('guest-login')));
    await pause(t);
    expect(find.byKey(const Key('phone-field')), findsOneWidget);
  });

  testWidgets('orders tab guard: cancel keeps context, sign-in resumes into orders', (t) async {
    final h = await bootGuest(t);
    await t.tap(find.byKey(const Key('tab-requests')));
    await pause(t);
    expect(find.byKey(const Key('auth-guard-reason')), findsOneWidget);
    expect(find.text('Войдите, чтобы просматривать свои заказы'), findsOneWidget);
    await t.tap(find.byKey(const Key('auth-guard-cancel')));
    await pause(t);
    expect(find.byKey(const Key('auth-guard-reason')), findsNothing);
    expect(find.byKey(const Key('orders-title')), findsNothing); // still on Home, nothing lost

    await t.tap(find.byKey(const Key('tab-requests')));
    await pause(t);
    await t.tap(find.byKey(const Key('auth-guard-login')));
    await pause(t);
    expect(find.byKey(const Key('phone-field')), findsOneWidget);
    await nativeSignIn(t);
    await pause(t);
    expect(h.controller.phase, SignInPhase.signedIn);
    expect(find.byKey(const Key('orders-title')), findsOneWidget); // resumed into the interrupted action
  });

  testWidgets('sign-out lands on the logged-out screen; continuing as guest enters the shell', (t) async {
    final h = await bootGuest(t);
    await nativeSignInFromGuest(t, h);
    expect(h.controller.phase, SignInPhase.signedIn);
    await t.tap(find.byKey(const Key('tab-profile')));
    await pause(t);
    await t.tap(find.byKey(const Key('menu-settings')));
    await pause(t);
    await t.tap(find.byKey(const Key('settings-logout')));
    await pause(t);
    await t.tap(find.byKey(const Key('logout-confirm')));
    await pause(t);
    expect(find.byKey(const Key('logged-out')), findsOneWidget);
    await t.tap(find.byKey(const Key('logged-out-guest')));
    await pause(t);
    expect(find.byKey(const Key('tab-home')), findsOneWidget);
    expect(find.byKey(const Key('guest-profile')), findsNothing); // Home tab, not forced anywhere
    await t.tap(find.byKey(const Key('tab-profile')));
    await pause(t);
    expect(find.byKey(const Key('guest-profile')), findsOneWidget); // guest again, no stale personal data
  });
}

/// Signs in through the pushed sign-in route (guest profile button), like a real guest would.
Future<void> nativeSignInFromGuest(WidgetTester t, Harness h) async {
  await t.tap(find.byKey(const Key('tab-profile')));
  await pause(t);
  await t.tap(find.byKey(const Key('guest-login')));
  await pause(t);
  await nativeSignIn(t);
  await pause(t);
}
