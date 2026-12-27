import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/shell/control_destination.dart';
import 'package:zangar_control/shell/destination_router.dart';
import 'package:zangar_control/shell/unsaved_guard.dart';
import 'package:zangar_push/zangar_push.dart';

import 'orders_test.dart' show FakeOrders;
import 'shell_test.dart' show shell, tab;
import 'support_test.dart' show FakeSupport;
import 'ui_test.dart' show FakeApi, dispute;

PushMessage push(String action, {String? targetId, String? bookingId}) =>
    PushMessage(eventId: 'e', action: action, targetId: targetId, bookingId: bookingId);

Widget app(Widget home) => MaterialApp(home: home);

class _Form extends StatefulWidget {
  const _Form();
  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  bool on = false;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Column(children: [
          const TextField(key: Key('f-name')),
          Switch(key: const Key('f-on'), value: on, onChanged: (v) => setState(() => on = v)),
          TextButton(key: const Key('f-save'), onPressed: () => Navigator.of(context).pop(true), child: const Text('save')),
          TextButton(key: const Key('f-back'), onPressed: () => Navigator.of(context).maybePop(false), child: const Text('back')),
        ]),
      );
}

Future<Future<bool?>> openForm(WidgetTester t) async {
  await t.pumpWidget(app(Builder(
    builder: (c) => TextButton(
      key: const Key('open'),
      onPressed: () {},
      child: const Text('open'),
    ),
  )));
  final ctx = t.element(find.byKey(const Key('open')));
  final f = Navigator.of(ctx).push<bool>(MaterialPageRoute<bool>(builder: (_) => const UnsavedChangesGuard(child: _Form())));
  await t.pumpAndSettle();
  return f;
}

void main() {
  group('ControlDestination parser', () {
    test('push actions map to destinations', () {
      expect(ControlDestination.fromPush(push('dispute_opened', targetId: 'd1')), const ControlDestination(ControlDestinationKind.dispute, 'd1'));
      expect(ControlDestination.fromPush(push('sla_dispute', bookingId: 'b1')), const ControlDestination(ControlDestinationKind.dispute, 'b1', true));
      expect(ControlDestination.fromPush(push('problem_reported', bookingId: 'b2')), const ControlDestination(ControlDestinationKind.order, 'b2'));
      expect(ControlDestination.fromPush(push('application_submitted', targetId: 'a1')), const ControlDestination(ControlDestinationKind.application, 'a1'));
      expect(ControlDestination.fromPush(push('support_message')).kind, ControlDestinationKind.support);
    });
    test('unknown, missing or hostile payloads fall back to Home', () {
      expect(ControlDestination.fromPush(push('nope')), ControlDestination.home);
      expect(ControlDestination.fromPush(push('problem_reported')), ControlDestination.home);
      expect(ControlDestination.fromPush(push('dispute_opened', targetId: '../../x?y')), ControlDestination.home);
      expect(ControlDestination.fromPush(push('application_submitted', targetId: 'a' * 200)), ControlDestination.home);
    });
    test('links', () {
      expect(ControlDestination.fromUri(Uri.parse('/control/orders/o1')), const ControlDestination(ControlDestinationKind.order, 'o1'));
      expect(ControlDestination.fromUri(Uri.parse('/disputes/d9')), const ControlDestination(ControlDestinationKind.dispute, 'd9'));
      expect(ControlDestination.fromUri(Uri.parse('/control/support')).kind, ControlDestinationKind.support);
      expect(ControlDestination.fromUri(Uri.parse('/control/orders')), ControlDestination.home);
      expect(ControlDestination.fromUri(Uri.parse('/control/unknown/1')), ControlDestination.home);
      expect(ControlDestination.fromUri(Uri.parse('/')), ControlDestination.home);
    });
  });

  group('DestinationRouter', () {
    final router = DestinationRouter(disputes: FakeApi([dispute()]), support: FakeSupport(), orders: FakeOrders());
    test('resolves existing targets, null for missing, home and offline', () async {
      expect(await router.resolve(const ControlDestination(ControlDestinationKind.dispute, 'd1')), isNotNull);
      expect(await router.resolve(const ControlDestination(ControlDestinationKind.dispute, 'b-d1', true)), isNotNull);
      expect(await router.resolve(const ControlDestination(ControlDestinationKind.dispute, 'zzz')), isNull);
      expect(await router.resolve(const ControlDestination(ControlDestinationKind.order, 'o1')), isNotNull);
      expect(await router.resolve(const ControlDestination(ControlDestinationKind.order, 'missing')), isNull);
      expect(await router.resolve(const ControlDestination(ControlDestinationKind.application, 'a1')), isNull, reason: 'no applications API');
      expect(await router.resolve(ControlDestination.home), isNull);
      final broken = FakeApi([dispute()])..listError = Exception('offline');
      final r = DestinationRouter(disputes: broken, support: FakeSupport());
      expect(await r.resolve(const ControlDestination(ControlDestinationKind.dispute, 'd1')), isNull);
    });
    test('pending destination is kept once, never for Home', () {
      final p = PendingDestination();
      p.remember(ControlDestination.home);
      expect(p.hasValue, isFalse);
      p.remember(const ControlDestination(ControlDestinationKind.order, 'o1'));
      expect(p.take(), const ControlDestination(ControlDestinationKind.order, 'o1'));
      expect(p.take(), isNull);
    });
    testWidgets('opening the same order twice does not stack a duplicate', (t) async {
      await t.pumpWidget(app(const Scaffold(body: Text('home'))));
      final nav = Navigator.of(t.element(find.text('home')));
      const d = ControlDestination(ControlDestinationKind.order, 'o1');
      final route = await t.runAsync(() => router.resolve(d));
      expect(DestinationRouter.isOnTop(nav, d), isFalse);
      nav.push(route!);
      await t.pumpAndSettle();
      expect(DestinationRouter.isOnTop(nav, d), isTrue);
      var depth = 0;
      nav.popUntil((r) {
        depth++;
        return r.isFirst;
      });
      expect(depth, 2);
    });
  });

  group('UnsavedChangesGuard', () {
    testWidgets('untouched form leaves on Back without asking', (t) async {
      final result = await openForm(t);
      await t.tap(find.byKey(const Key('f-back')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('unsaved-dialog')), findsNothing);
      expect(await result, isFalse);
    });
    testWidgets('edited form asks; Stay keeps it, Discard leaves', (t) async {
      final result = await openForm(t);
      await t.enterText(find.byKey(const Key('f-name')), 'x');
      await t.pump();
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.byKey(const Key('unsaved-dialog')), findsOneWidget);
      await t.tap(find.byKey(const Key('unsaved-stay')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('f-name')), findsOneWidget);
      await t.tap(find.byKey(const Key('f-back')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('unsaved-discard')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('f-name')), findsNothing);
      expect(await result, isFalse);
    });
    testWidgets('switch change counts, reverting it clears the guard, saving never asks', (t) async {
      final result = await openForm(t);
      await t.tap(find.byKey(const Key('f-on')));
      await t.pump();
      await t.tap(find.byKey(const Key('f-on')));
      await t.pump();
      await t.tap(find.byKey(const Key('f-back')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('unsaved-dialog')), findsNothing);
      expect(await result, isFalse);
    });
    testWidgets('programmatic pop after save is not intercepted', (t) async {
      final result = await openForm(t);
      await t.enterText(find.byKey(const Key('f-name')), 'x');
      await t.tap(find.byKey(const Key('f-save')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('unsaved-dialog')), findsNothing);
      expect(await result, isTrue);
    });
  });

  group('Back with dialogs in the shell', () {
    final android = TargetPlatformVariant.only(TargetPlatform.android);
    testWidgets('Back closes a dialog first and does not leave the shell', variant: android, (t) async {
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
        calls.add(c);
        return null;
      });
      addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await shell(t);
      await tab(t, 'tab-disputes-support');
      showDialog<void>(context: t.element(find.byKey(const Key('tab-disputes-support'))), builder: (_) => const AlertDialog(key: Key('dlg'), title: Text('x')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('dlg')), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.byKey(const Key('dlg')), findsNothing);
      expect(find.byKey(const Key('dispute-d1')), findsOneWidget, reason: 'still on the section');
      expect(calls.any((c) => c.method == 'SystemNavigator.pop'), isFalse);
    });
  });
}
