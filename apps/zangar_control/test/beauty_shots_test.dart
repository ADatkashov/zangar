import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/beauty/beauty_domain.dart';
import 'package:zangar_control/flags/platform_flags.dart';
import 'package:zangar_control/shell/app_settings.dart';
import 'package:zangar_control/shell/control_shell.dart';

import 'onboarding_test.dart' show FakePartners;
import 'support/beauty_fake.dart';
import 'support/flags_fake.dart';
import 'support/shot.dart';
import 'support_test.dart' show FakeSupport;
import 'ui_test.dart' show FakeApi, dispute;

/// Opt-in captures of the Beauty direction (see support/shot.dart), compared with Control Design V2.
void main() {
  Future<void> shot(WidgetTester t, String name, Size size, List<String> path, {ThemeMode mode = ThemeMode.light}) async {
    final domain = BeautyDomain(FakeBeauty().api, cities: (_) async => const [('almaty', 'Алматы')]);
    await domain.load();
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
      settle: (t) async {
        await t.pumpAndSettle();
        for (final step in ['domain-beauty', ...path]) {
          if (find.byKey(Key(step)).evaluate().isEmpty) {
            // The wide top bar keeps the directions in a menu; other entries are behind «Ещё» on a phone.
            final menu = step.startsWith('domain-') && find.byKey(const Key('domain-switch')).evaluate().isNotEmpty;
            await t.tap(find.byKey(Key(menu ? 'domain-switch' : 'tab-more')));
            await t.pumpAndSettle();
          }
          await t.tap(find.byKey(Key(step)));
          await t.pumpAndSettle();
          // A wide list only selects the salon; its card opens from the side panel.
          if (step == 'beauty-salon-s1' && find.byKey(const Key('beauty-salon-open')).evaluate().isNotEmpty) {
            await t.tap(find.byKey(const Key('beauty-salon-open')));
            await t.pumpAndSettle();
          }
        }
      },
    );
  }

  const desktop = Size(1440, 900), phone = Size(390, 844);
  const screens = {
    'dashboard': <String>[],
    'appointments': ['tab-orders'],
    'appointment': ['tab-orders', 'beauty-appointment-a1'],
    'salons': ['tab-business'],
    'salon': ['tab-business', 'beauty-salon-s1'],
    'specialists': ['tab-business', 'beauty-salon-s1', 'beauty-tab-masters'],
    'services': ['tab-business', 'beauty-salon-s1', 'beauty-tab-services'],
    'history': ['tab-business', 'beauty-salon-s1', 'beauty-tab-history'],
    'restrict': ['tab-business', 'beauty-salon-s1', 'beauty-suspend-s1'],
    'form': ['tab-business', 'beauty-salon-new'],
    'invite': ['tab-admins', 'beauty-operator-new'],
    'reviews': ['tab-reviews'],
    'catalog': ['tab-catalog'],
    'analytics': ['tab-analytics'],
    'operators': ['tab-admins'],
  };
  for (final MapEntry(key: name, value: path) in screens.entries) {
    testWidgets('$name desktop', (t) => shot(t, 'beauty-$name-desktop-light', desktop, path), skip: !shotsEnabled);
    // The phone card of a salon has no history (V3.1 127:252200).
    testWidgets('$name phone', (t) => shot(t, 'beauty-$name-phone-light', phone, path),
        skip: !shotsEnabled || name == 'history');
  }
  testWidgets('flags desktop', (t) async {
    final flags = PlatformFlags(FakeFlags().api);
    await flags.load();
    await captureScreen(
      t,
      'flags-desktop-light',
      ControlShell(
        api: FakeApi([dispute()]),
        partners: FakePartners(),
        support: FakeSupport(),
        settings: AppSettings(),
        onSignOut: () {},
        flags: flags,
      ),
      logical: desktop,
      settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('tab-flags')));
        await t.pumpAndSettle();
      },
    );
  }, skip: !shotsEnabled);
  testWidgets('dashboard dark',
      (t) => shot(t, 'beauty-dashboard-desktop-dark', desktop, const [], mode: ThemeMode.dark), skip: !shotsEnabled);
}
