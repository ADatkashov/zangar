import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pause(WidgetTester t) async {
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
  await t.pumpAndSettle();
}

/// Scrolls Home until [key] is built and visible (the Design V2 blocks push the server sections below the first screen).
Future<void> showOnHome(WidgetTester t, String key) async {
  final list = find.descendant(of: find.byKey(const Key('super-home')), matching: find.byType(Scrollable)).first;
  await t.scrollUntilVisible(find.byKey(Key(key)), 150, scrollable: list);
  await t.ensureVisible(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

Future<void> tapOnHome(WidgetTester t, String key) async {
  await showOnHome(t, key);
  await t.tap(find.byKey(Key(key)));
  await _pause(t);
}

/// The Services tab down to the home services catalog: the hub, then "Home & repair" unless the catalog is already open.
Future<void> openCatalogTab(WidgetTester t) async {
  await t.tap(find.byKey(const Key('tab-catalog')));
  await _pause(t);
  if (find.byKey(const Key('services-hub')).evaluate().isEmpty) return;
  await t.ensureVisible(find.byKey(const Key('vertical-home_services')));
  await t.tap(find.byKey(const Key('vertical-home_services')));
  await _pause(t);
}
