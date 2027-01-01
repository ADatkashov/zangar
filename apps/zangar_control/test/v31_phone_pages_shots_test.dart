import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/phone_pages.dart';
import 'support/shot.dart';

/// V3.1 phone captures: 9615:422321 (channels), 9615:422295 (integrations), 9615:422308 (maintenance),
/// 127:251964 (problem orders); the event center has no V3.1 frame. All data is synthetic.
Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(find.byKey(Key(key)).first);
  await t.tap(find.byKey(Key(key)).first);
  await t.pumpAndSettle();
}

void main() {
  const phone = Size(390, 844);
  for (final (name, keys) in [
    ('channels', ['tab-more', 'tab-settings', 'set-open-notifications']),
    ('integrations', ['tab-more', 'tab-settings', 'set-open-integrations']),
    ('maintenance', ['tab-more', 'tab-settings', 'set-open-maintenance']),
    ('events', ['tab-more', 'tab-indicators', 'open-events']),
    ('problems', ['tab-queues']),
  ]) {
    for (final (suffix, mode) in [('', ThemeMode.light), ('-dark', ThemeMode.dark)]) {
      testWidgets('capture v31 phone $name$suffix', skip: !shotsEnabled, (t) async {
        await captureScreen(t, '$name$suffix', phoneShell(), logical: phone, mode: mode, settle: (t) async {
          await t.pumpAndSettle();
          for (final key in keys) {
            await _tap(t, key);
          }
        });
      });
    }
  }
}
