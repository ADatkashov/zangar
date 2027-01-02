import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/beauty/beauty_domain.dart';

import 'support/beauty_fake.dart';
import 'support/shot.dart';
import 'v31_today_shots_test.dart' show todayShotApp;

/// V3.1 phone shell: 127:245682 / 127:255343 (Today), 127:253928 (More), 127:251964 (Queues), 127:253973 (Search),
/// 127:252188 (Beauty). All data is synthetic.
Future<void> _tap(WidgetTester t, String key) async {
  final finder = find.byKey(Key(key));
  if (finder.evaluate().isEmpty) return; // not there before the port
  await t.ensureVisible(finder.first);
  await t.tap(finder.first);
  await t.pumpAndSettle();
}

Future<void> Function(WidgetTester) _after(List<String> keys, {String? query}) => (t) async {
  await t.pumpAndSettle();
  for (final key in keys) {
    await _tap(t, key);
  }
  if (query != null && find.byType(TextField).evaluate().isNotEmpty) {
    await t.enterText(find.byType(TextField).last, query);
    await t.pump(const Duration(milliseconds: 600));
    await t.pumpAndSettle();
  }
};

void main() {
  const phone = Size(390, 844);
  for (final (name, keys, query, mode, lang) in [
    ('today', <String>[], null, ThemeMode.light, 'ru'),
    ('today-dark', <String>[], null, ThemeMode.dark, 'ru'),
    ('today-kk', <String>[], null, ThemeMode.light, 'kk'),
    ('today-en', <String>[], null, ThemeMode.light, 'en'),
    ('more', ['tab-more'], null, ThemeMode.light, 'ru'),
    ('queues', ['tab-queues'], null, ThemeMode.light, 'ru'),
    ('orders', ['tab-orders'], null, ThemeMode.light, 'ru'),
    ('search', ['tab-search'], 'а', ThemeMode.light, 'ru'),
    ('indicators', ['tab-more', 'tab-indicators'], null, ThemeMode.light, 'ru'),
    ('support', ['overview-support'], null, ThemeMode.light, 'ru'),
  ]) {
    testWidgets('capture v31 shell $name', skip: !shotsEnabled, (t) async {
      await captureScreen(t, name, todayShotApp(), logical: phone, mode: mode, locale: Locale(lang), settle: _after(keys, query: query));
    });
  }
  testWidgets('capture v31 shell beauty more', skip: !shotsEnabled, (t) async {
    final domain = BeautyDomain(FakeBeauty().api, cities: (_) async => const [('almaty', 'Алматы')]);
    await domain.load();
    await captureScreen(t, 'beauty-more', todayShotApp(domains: [domain]), logical: phone, settle: _after(['tab-more']));
  });
  testWidgets('capture v31 shell desktop', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'desktop', todayShotApp(), logical: const Size(1440, 900));
  });
}
