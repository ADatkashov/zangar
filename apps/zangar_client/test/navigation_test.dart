import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/auth/auth_controller.dart';

import 'booking_test.dart' show FakeBackend, electrician, pause, signedIn;
import 'guest_test.dart' show bootGuest;
import 'support/shell_steps.dart';

/// System Back (Android button / gesture, iOS swipe-back both arrive as `popRoute`). Returns true when the app
/// would have been closed (`SystemNavigator.pop`) — i.e. the back press was NOT consumed inside the app.
Future<bool> systemBack(WidgetTester t) async {
  var exited = false;
  t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'SystemNavigator.pop') exited = true;
    return null;
  });
  addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
  await t.binding.handlePopRoute();
  await pause(t);
  return exited;
}

void main() {
  group('Back never closes the app on a nested screen', () {
    testWidgets('Orders tab -> Back returns to Home, a second Back at the root exits', (t) async {
      await signedIn(t, FakeBackend(services: [electrician]), openServices: false);
      await t.tap(find.byKey(const Key('tab-requests')));
      await pause(t);
      expect(find.byKey(const Key('orders-title')), findsOneWidget);
      expect(await systemBack(t), isFalse);
      expect(find.byKey(const Key('super-home')), findsOneWidget);
      expect(await systemBack(t), isTrue); // Home is the root: OS rules apply
    });

    testWidgets('Profile tab -> Back returns to Home', (t) async {
      await signedIn(t, FakeBackend(services: [electrician]), openServices: false);
      await t.tap(find.byKey(const Key('tab-profile')));
      await pause(t);
      expect(await systemBack(t), isFalse);
      expect(find.byKey(const Key('super-home')), findsOneWidget);
    });

    testWidgets('Catalog opened through Services returns to the hub, then Home', (t) async {
      await signedIn(t, FakeBackend(services: [electrician]), openServices: false);
      await t.tap(find.byKey(const Key('tab-requests')));
      await pause(t);
      await openCatalogTab(t);
      await pause(t);
      expect(find.byKey(const Key('catalog')), findsOneWidget);
      expect(await systemBack(t), isFalse);
      expect(find.byKey(const Key('services-hub')), findsOneWidget);
      expect(await systemBack(t), isFalse);
      expect(find.byKey(const Key('super-home')), findsOneWidget);
    });

    testWidgets('a pushed screen is popped before the shell reacts; the tab is preserved underneath', (t) async {
      await signedIn(t, FakeBackend(services: [electrician]), openServices: false);
      await t.tap(find.byKey(const Key('tab-profile')));
      await pause(t);
      final nav = t.state<NavigatorState>(find.byType(Navigator).first);
      nav.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('pushed', key: Key('pushed')))));
      await pause(t);
      expect(find.byKey(const Key('pushed')), findsOneWidget);
      expect(await systemBack(t), isFalse);
      expect(find.byKey(const Key('pushed')), findsNothing);
      expect(find.byKey(const Key('tab-profile')), findsOneWidget); // still on the Profile tab, not reset to Home
      expect(find.byKey(const Key('super-home')), findsNothing);
    });

    testWidgets('an open dialog/sheet closes first and the screen below stays', (t) async {
      await bootGuest(t);
      await t.tap(find.byKey(const Key('tab-profile')));
      await pause(t);
      await t.tap(find.byKey(const Key('guest-support')));
      await pause(t);
      expect(find.byKey(const Key('auth-guard-reason')), findsOneWidget);
      expect(await systemBack(t), isFalse);
      expect(find.byKey(const Key('auth-guard-reason')), findsNothing);
      expect(find.byKey(const Key('guest-profile')), findsOneWidget);
    });
  });

  group('Sign-in navigation', () {
    testWidgets('guest: sign-in pushed from the profile returns to the profile on Back', (t) async {
      await bootGuest(t);
      await t.tap(find.byKey(const Key('tab-profile')));
      await pause(t);
      await t.tap(find.byKey(const Key('guest-login')));
      await pause(t);
      expect(find.byKey(const Key('phone-field')), findsOneWidget);
      expect(await systemBack(t), isFalse);
      expect(find.byKey(const Key('guest-profile')), findsOneWidget);
    });

    testWidgets('code step: Back returns to the phone step, not out of sign-in', (t) async {
      final h = await bootGuest(t);
      await t.tap(find.byKey(const Key('tab-profile')));
      await pause(t);
      await t.tap(find.byKey(const Key('guest-login')));
      await pause(t);
      await t.enterText(find.byKey(const Key('phone-field')), '701 999 00 01');
      await t.pumpAndSettle();
      await t.ensureVisible(find.byKey(const Key('sign-in')));
      await t.tap(find.byKey(const Key('sign-in')));
      await pause(t);
      expect(h.controller.phase, SignInPhase.codeEntry);
      expect(await systemBack(t), isFalse);
      expect(h.controller.phase, isNot(SignInPhase.codeEntry));
      expect(find.byKey(const Key('phone-field')), findsOneWidget);
    });
  });
}
