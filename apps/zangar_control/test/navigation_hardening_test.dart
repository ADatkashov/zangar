import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/auth/control_auth.dart';
import 'package:zangar_control/auth/web_auth_browser.dart';
import 'package:zangar_control/app.dart';
import 'package:zangar_control/shell/control_destination.dart';
import 'package:zangar_control/shell/destination_router.dart';
import 'package:zangar_control/shell/destination_tracker.dart';
import 'package:zangar_control/shell/unsaved_guard.dart';
import 'package:zangar_control/ui/admins/operator_dialogs.dart';
import 'package:zangar_control/ui/dispute_screen.dart';
import 'package:zangar_control/ui/orders_screen.dart';
import 'package:zangar_identity/zangar_identity.dart';

import 'onboarding_test.dart' show FakePartners;
import 'orders_test.dart' show FakeOrders;
import 'shell_test.dart' show shell, tab;
import 'support/admin_fakes.dart' show op;
import 'support_test.dart' show FakeSupport;
import 'ui_test.dart' show FakeApi, dispute;

/// Navigation hardening: OS link intake, one screen per destination, return-to-action after sign-in, unsaved-changes
/// guard on dialogs, Back / swipe-back scenarios (the shell-level Back scenarios live in navigation_back_test.dart).
final _android = TargetPlatformVariant.only(TargetPlatform.android);
final _ios = TargetPlatformVariant.only(TargetPlatform.iOS);

ControlAuth _auth() => ControlAuth(
  session: IdentitySession(
    config: IdentityConfig.forApp(IdentityApp.control, issuer: 'https://issuer.test'),
    browser: WebAuthBrowser(),
    store: InMemoryStore(),
  ),
);

Future<ControlAuth> _app(WidgetTester t, {bool signedIn = true}) async {
  t.view.physicalSize = const Size(800, 1200);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  t.platformDispatcher.localesTestValue = [const Locale('ru')];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  final auth = _auth();
  addTearDown(auth.dispose);
  await auth.bootstrap();
  if (signedIn) await auth.completeNative();
  await t.pumpWidget(
    ControlApp(
      auth: auth,
      api: FakeApi([dispute()]),
      partners: FakePartners(),
      support: FakeSupport(),
      orders: FakeOrders(),
    ),
  );
  await t.pumpAndSettle();
  return auth;
}

/// Delivers [url] exactly as the engine does for an App Link / Universal Link (`flutter/navigation`).
Future<void> _link(WidgetTester t, String url) async {
  final message = const JSONMethodCodec().encodeMethodCall(MethodCall('pushRouteInformation', {'location': url}));
  await t.binding.defaultBinaryMessenger.handlePlatformMessage('flutter/navigation', message, (_) {});
  await t.pumpAndSettle();
}

int _depth(WidgetTester t) {
  var n = 0;
  Navigator.of(t.element(find.byType(Scaffold).first), rootNavigator: true).popUntil((r) {
    n++;
    return r.isFirst;
  });
  return n;
}

void main() {
  group('OS link intake', () {
    test('links parse only to Control destinations', () {
      expect(ControlDestination.fromLink(Uri.parse('https://c.test/control/orders/o1')), const ControlDestination(ControlDestinationKind.order, 'o1'));
      expect(ControlDestination.fromLink(Uri.parse('zangar-control://open/control/disputes/d1')), const ControlDestination(ControlDestinationKind.dispute, 'd1'));
      expect(ControlDestination.fromLink(Uri.parse('/control/support')).kind, ControlDestinationKind.support);
      expect(ControlDestination.fromLink(Uri.parse('zangar-control://callback?code=abc&state=s')), ControlDestination.home, reason: 'OIDC callback is not a destination');
      expect(ControlDestination.fromLink(Uri.parse('zangar-control://orders/o1')), ControlDestination.home);
      expect(ControlDestination.fromLink(Uri.parse('javascript:alert(1)')), ControlDestination.home);
      expect(ControlDestination.fromLink(Uri.parse('http://c.test/control/orders/o1')), ControlDestination.home, reason: 'plain http is refused');
      expect(ControlDestination.fromLink(Uri.parse('https://c.test/control/orders/..%2F..')), ControlDestination.home);
    });

    testWidgets('a link opens the order once; repeating it does not stack a second screen', (t) async {
      await _app(t);
      await _link(t, 'https://c.test/control/orders/o1');
      expect(find.byType(OrderDetailScreen), findsOneWidget);
      final depth = _depth(t);
      await _link(t, 'https://c.test/control/orders/o1');
      await _link(t, 'https://c.test/control/orders/o1');
      expect(find.byType(OrderDetailScreen), findsOneWidget);
      expect(_depth(t), depth);
    });

    testWidgets('opening an order that is below another screen reveals it instead of duplicating', (t) async {
      await _app(t);
      await _link(t, 'https://c.test/control/orders/o1');
      await _link(t, 'https://c.test/control/disputes/d1');
      expect(find.byType(DisputeScreen), findsOneWidget);
      final depth = _depth(t);
      await _link(t, 'https://c.test/control/orders/o1');
      expect(find.byType(DisputeScreen), findsNothing, reason: 'screens above the target are closed');
      expect(find.byType(OrderDetailScreen), findsOneWidget);
      expect(_depth(t), depth - 1, reason: 'no cycle, stack shrinks');
    });

    testWidgets('unknown link, missing target and OIDC callback leave the console where it is', (t) async {
      await _app(t);
      final before = _depth(t);
      await _link(t, 'https://c.test/control/orders/missing');
      await _link(t, 'https://c.test/control/nope/1');
      await _link(t, 'zangar-control://callback?code=abc');
      expect(find.byType(OrderDetailScreen), findsNothing);
      expect(_depth(t), before);
    });

    testWidgets('a link received while signed out is remembered and opened once after sign-in', (t) async {
      final auth = await _app(t, signedIn: false);
      await _link(t, 'https://c.test/control/orders/o1');
      expect(find.byType(OrderDetailScreen), findsNothing);
      await auth.completeNative();
      await t.pumpAndSettle();
      expect(find.byType(OrderDetailScreen), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.byType(OrderDetailScreen), findsNothing, reason: 'the pending target is consumed, not reopened');
    });
  });

  group('DestinationTracker', () {
    testWidgets('does not close a screen with unsaved input above the target', (t) async {
      final tracker = DestinationTracker();
      final key = DestinationRouter.keyOf(const ControlDestination(ControlDestinationKind.order, 'o1'));
      await t.pumpWidget(MaterialApp(navigatorObservers: [tracker], home: const Scaffold(body: Text('base'))));
      final nav = Navigator.of(t.element(find.text('base')));
      nav.push(MaterialPageRoute<void>(settings: RouteSettings(name: key), builder: (_) => const Scaffold(body: Text('order'))));
      await t.pumpAndSettle();
      expect(tracker.isOpen(key), isTrue);
      nav.push(MaterialPageRoute<bool>(builder: (_) => const UnsavedChangesGuard(child: Scaffold(body: TextField(key: Key('x'))))));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('x')), 'draft');
      expect(await tracker.reveal(nav, key), isTrue);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('unsaved-dialog')), findsOneWidget, reason: 'the operator decides');
      expect(find.byKey(const Key('x')), findsOneWidget);
      await t.tap(find.byKey(const Key('unsaved-discard')));
      await t.pumpAndSettle();
      expect(find.text('order'), findsOneWidget);
      nav.pop();
      await t.pumpAndSettle();
      expect(tracker.isOpen(key), isFalse, reason: 'closed screens are forgotten');
    });
  });

  group('Unsaved changes: dialogs', () {
    final op1 = op('s-2', 'Aigerim Support', 'support');

    testWidgets('reason dialog: Back with typed text asks; Stay keeps it, Discard closes as Cancel', (t) async {
      await t.pumpWidget(const MaterialApp(home: Scaffold(body: Text('base'))));
      final ctx = t.element(find.text('base'));
      final result = showReasonDialog(ctx, title: 'T', body: 'B', confirm: 'OK');
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('reason-field')), 'причина');
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.byKey(const Key('unsaved-dialog')), findsOneWidget);
      await t.tap(find.byKey(const Key('unsaved-stay')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('reason-field')), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('unsaved-discard')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('reason-field')), findsNothing);
      expect(await result, isNull);
    });

    testWidgets('reason dialog: untouched Back and confirm never ask', (t) async {
      await t.pumpWidget(const MaterialApp(home: Scaffold(body: Text('base'))));
      final ctx = t.element(find.text('base'));
      var result = showReasonDialog(ctx, title: 'T', body: 'B', confirm: 'OK');
      await t.pumpAndSettle();
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.byKey(const Key('unsaved-dialog')), findsNothing);
      expect(await result, isNull);
      result = showReasonDialog(ctx, title: 'T', body: 'B', confirm: 'OK');
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('reason-field')), 'x');
      await t.tap(find.byKey(const Key('reason-confirm')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('unsaved-dialog')), findsNothing);
      expect(await result, 'x');
    });

    testWidgets('role dialog: a changed role counts as unsaved input', (t) async {
      await t.pumpWidget(const MaterialApp(home: Scaffold(body: Text('base'))));
      final result = showRoleDialog(t.element(find.text('base')), op1);
      await t.pumpAndSettle();
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.byKey(const Key('role-field')), findsNothing, reason: 'untouched: closes without asking');
      expect(await result, isNull);

      final second = showRoleDialog(t.element(find.text('base')), op1);
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('reason-field')), 'повышение');
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.byKey(const Key('unsaved-dialog')), findsOneWidget);
      await t.tap(find.byKey(const Key('unsaved-discard')));
      await t.pumpAndSettle();
      expect(await second, isNull);
    });

    testWidgets('dialog dismissed by tapping the barrier is guarded the same way', (t) async {
      await t.pumpWidget(const MaterialApp(home: Scaffold(body: Text('base'))));
      showReasonDialog(t.element(find.text('base')), title: 'T', body: 'B', confirm: 'OK');
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('reason-field')), 'x');
      await t.tapAt(const Offset(4, 4));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('unsaved-dialog')), findsOneWidget);
    });
  });

  group('Back inside the shell', () {
    final calls = <MethodCall>[];
    setUp(() {
      calls.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
        calls.add(c);
        return null;
      });
    });
    tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    bool exited() => calls.any((c) => c.method == 'SystemNavigator.pop');

    testWidgets('wide: switching sections keeps the pushed detail of the one left behind', variant: _android, (t) async {
      await shell(t, size: const Size(1400, 900));
      await tab(t, 'tab-disputes-support');
      await t.tap(find.byKey(const Key('dispute-d1')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('dispute-actions')), findsOneWidget);
      await tab(t, 'tab-overview');
      expect(find.byKey(const Key('dispute-actions')), findsNothing);
      await tab(t, 'tab-disputes-support');
      expect(find.byKey(const Key('dispute-actions')), findsOneWidget, reason: 'stack of the section is preserved');
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.byKey(const Key('dispute-actions')), findsNothing);
      expect(find.byKey(const Key('dispute-d1')), findsOneWidget);
      expect(exited(), isFalse);
    });

    testWidgets('compact: switching sections keeps the typed filter of the one left behind', variant: _android, (t) async {
      await shell(t, withCatalog: true);
      await tab(t, 'tab-catalog');
      await t.enterText(find.byKey(const Key('cat-search')), 'Электрик');
      await t.pumpAndSettle();
      await tab(t, 'tab-overview');
      expect(find.byKey(const Key('cat-search')), findsNothing);
      await tab(t, 'tab-catalog');
      expect(t.widget<TextField>(find.byKey(const Key('cat-search'))).controller?.text, 'Электрик');
    });

    testWidgets('Back from a nested screen of a non-home section never exits (two Backs: list, then Home)', variant: _android, (t) async {
      await shell(t, size: const Size(1400, 900));
      await tab(t, 'tab-disputes-support');
      await t.tap(find.byKey(const Key('dispute-d1')));
      await t.pumpAndSettle();
      await t.binding.handlePopRoute();
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(exited(), isFalse);
      expect(find.byKey(const Key('dispute-d1')), findsNothing, reason: 'on Home');
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(exited(), isTrue, reason: 'only the root exits');
    });

    testWidgets('iOS: Back at the root never exits the app', variant: _ios, (t) async {
      await shell(t);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(exited(), isFalse);
    });

    testWidgets('iOS: edge swipe returns from a detail to the list inside the shell', variant: _ios, (t) async {
      await shell(t, size: const Size(1400, 900));
      await tab(t, 'tab-disputes-support');
      await t.tap(find.byKey(const Key('dispute-d1')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('dispute-actions')), findsOneWidget);
      final edge = t.getTopLeft(find.ancestor(of: find.byKey(const Key('dispute-actions')), matching: find.byType(Scaffold)).first).dx;
      await t.dragFrom(Offset(edge + 6, 450), const Offset(700, 0));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('dispute-actions')), findsNothing);
      expect(find.byKey(const Key('dispute-d1')), findsOneWidget);
    });

    testWidgets('a dialog above a detail: Back closes the dialog only, a second Back closes the detail', variant: _android, (t) async {
      await shell(t, size: const Size(1400, 900));
      await tab(t, 'tab-disputes-support');
      await t.tap(find.byKey(const Key('dispute-d1')));
      await t.pumpAndSettle();
      showDialog<void>(context: t.element(find.byKey(const Key('dispute-actions'))), builder: (_) => const AlertDialog(key: Key('dlg'), title: Text('x')));
      await t.pumpAndSettle();
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.byKey(const Key('dlg')), findsNothing);
      expect(find.byKey(const Key('dispute-actions')), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.byKey(const Key('dispute-actions')), findsNothing);
      expect(exited(), isFalse);
    });

    testWidgets('a dirty dialog above the shell: Back asks first and never leaves the section', variant: _android, (t) async {
      await shell(t, size: const Size(1400, 900));
      await tab(t, 'tab-disputes-support');
      showReasonDialog(t.element(find.byKey(const Key('tab-disputes-support'))), title: 'T', body: 'B', confirm: 'OK');
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('reason-field')), 'x');
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.byKey(const Key('unsaved-dialog')), findsOneWidget);
      await t.tap(find.byKey(const Key('unsaved-discard')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('reason-field')), findsNothing);
      expect(find.byKey(const Key('dispute-d1')), findsOneWidget);
      expect(exited(), isFalse);
    });
  });
}
