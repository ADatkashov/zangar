import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/beauty/beauty_domain.dart';
import 'package:zangar_control/shell/app_settings.dart';
import 'package:zangar_control/shell/control_shell.dart';

import 'onboarding_test.dart' show FakePartners;
import 'support/beauty_fake.dart';
import 'support/shot.dart';
import 'support_test.dart' show FakeSupport;
import 'ui_test.dart' show FakeApi, dispute;

/// Opt-in captures of the Beauty client block (see support/shot.dart). Figma V3.1 has no frame for the list.
void main() {
  Future<void> shot(WidgetTester t, String name, Size size,
      {String? open, ThemeMode mode = ThemeMode.light, String lang = 'ru'}) async {
    final fake = FakeBeauty();
    fake.blocked['5b0c7a1e-9d34-4f6a-8c21-0a1b2c3d4e5f'] = 'Повторные неявки';
    final domain = BeautyDomain(fake.api);
    await domain.load();
    Future<void> tap(WidgetTester t, String key) async {
      await t.tap(find.byKey(Key(key)));
      await t.pumpAndSettle();
    }

    await captureScreen(
      t,
      name,
      ControlShell(
        api: FakeApi([dispute()]),
        partners: FakePartners(),
        support: FakeSupport(),
        settings: AppSettings(),
        onSignOut: () {},
        domains: [domain],
      ),
      logical: size,
      mode: mode,
      locale: Locale(lang),
      settle: (t) async {
        await t.pumpAndSettle();
        if (find.byKey(const Key('domain-beauty')).evaluate().isEmpty) {
          await tap(t, find.byKey(const Key('domain-switch')).evaluate().isEmpty ? 'tab-more' : 'domain-switch');
        }
        await tap(t, 'domain-beauty');
        if (find.byKey(const Key('tab-clients')).evaluate().isEmpty) await tap(t, 'tab-more');
        await tap(t, 'tab-clients');
        if (open != null) await tap(t, open);
      },
    );
  }

  const desktop = Size(1440, 900), phone = Size(390, 844);
  for (final (size, device) in const [(desktop, 'desktop'), (phone, 'phone')]) {
    for (final (mode, theme) in const [(ThemeMode.light, 'light'), (ThemeMode.dark, 'dark')]) {
      testWidgets('list $device $theme', (t) => shot(t, 'list-$device-$theme', size, mode: mode), skip: !shotsEnabled);
      testWidgets('block $device $theme', (t) => shot(t, 'block-$device-$theme', size, mode: mode, open: 'beauty-block-new'),
          skip: !shotsEnabled);
    }
    testWidgets('unblock $device',
        (t) => shot(t, 'unblock-$device-light', size, open: 'beauty-unblock-client-1'), skip: !shotsEnabled);
  }
  testWidgets('list kk', (t) => shot(t, 'list-desktop-kk', desktop, lang: 'kk'), skip: !shotsEnabled);
  testWidgets('list en', (t) => shot(t, 'list-desktop-en', desktop, lang: 'en'), skip: !shotsEnabled);
}
