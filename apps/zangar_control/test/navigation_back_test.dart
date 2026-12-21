import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'shell_test.dart' show shell, tab;

/// Regression for "Back closes the app from nested screens": system Back (Android button / gesture) goes through
/// `ControlShell`'s central policy: drawer, then the section's pushed screens, then Home, and only Home exits.
void main() {
  final platformCalls = <MethodCall>[];
  final android = TargetPlatformVariant.only(TargetPlatform.android);

  setUp(() {
    platformCalls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          platformCalls.add(call);
          return null;
        });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  bool exited() => platformCalls.any((c) => c.method == 'SystemNavigator.pop');

  testWidgets(
    'wide: Back from a pushed detail returns to the list and keeps the app open',
    variant: android,
    (t) async {
      await shell(t, size: const Size(1400, 900));
      await tab(t, 'tab-disputes-support');
      await t.tap(find.byKey(const Key('dispute-d1')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('dispute-actions')), findsOneWidget);

      await t.binding.handlePopRoute();
      await t.pumpAndSettle();

      expect(find.byKey(const Key('dispute-actions')), findsNothing);
      expect(
        find.byKey(const Key('dispute-d1')),
        findsOneWidget,
      ); // list is back
      expect(
        find.byKey(const Key('tab-disputes-support')),
        findsOneWidget,
      ); // shell intact
      expect(exited(), isFalse);
    },
  );

  testWidgets(
    'wide: Back from a section root goes Home; only Home exits',
    variant: android,
    (t) async {
      await shell(t, size: const Size(1400, 900));
      await tab(t, 'tab-disputes-support');

      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(exited(), isFalse);
      expect(
        find.byKey(const Key('dispute-d1')),
        findsNothing,
      ); // left the disputes section

      await t.binding.handlePopRoute(); // now on Home
      await t.pumpAndSettle();
      expect(exited(), isTrue);
    },
  );

  testWidgets(
    'compact: Back from a pushed detail returns to the list without exiting',
    variant: android,
    (t) async {
      await shell(t);
      await tab(t, 'tab-disputes-support');
      await t.tap(find.byKey(const Key('dispute-d1')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('dispute-actions')), findsOneWidget);

      await t.binding.handlePopRoute();
      await t.pumpAndSettle();

      expect(find.byKey(const Key('dispute-actions')), findsNothing);
      expect(exited(), isFalse);
    },
  );

  testWidgets(
    'compact: Back closes the open drawer first, then exits only from Home',
    variant: android,
    (t) async {
      await shell(t);
      await t.tap(find.byKey(const Key('tab-more')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('tab-settings')), findsOneWidget);

      await t.binding.handlePopRoute(); // closes the drawer
      await t.pumpAndSettle();
      expect(find.byKey(const Key('tab-settings')), findsNothing);
      expect(exited(), isFalse);

      await t.binding.handlePopRoute(); // Home: exit allowed
      await t.pumpAndSettle();
      expect(exited(), isTrue);
    },
  );
}
