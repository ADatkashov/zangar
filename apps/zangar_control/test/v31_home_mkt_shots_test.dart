import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/shell/app_settings.dart';
import 'package:zangar_control/shell/control_phone_bar.dart';
import 'package:zangar_control/shell/control_shell.dart';
import 'package:zangar_control/shell/shell_layout.dart';
import 'package:zangar_control/ui/marketing_screen.dart';

import 'marketing_center_wired_test.dart' show FakeCenter;
import 'marketing_test.dart' show FakeBanners;
import 'onboarding_test.dart' show FakePartners;
import 'promo_screens_test.dart' show FakePromos;
import 'support/home_fakes.dart';
import 'support/ops_server.dart';
import 'support/shot.dart';
import 'support_test.dart' show FakeSupport;
import 'ui_test.dart' show FakeApi;

/// Opt-in captures of the home screen editor and marketing (Figma 127:246882, 127:246978, 127:249481, 127:249545).
void main() {
  const phone = Size(390, 844);
  const wide = Size(1440, 900);

  Widget shell() => ControlShell(
    api: FakeApi([]), partners: FakePartners(), support: FakeSupport(), catalog: HomeCatalog(),
    banners: FakeBanners(), home: FakeHomeApi(), settings: AppSettings(), onSignOut: () {},
  );

  Future<void> tapKey(WidgetTester t, String key) async {
    await t.ensureVisible(find.byKey(Key(key)));
    await t.pumpAndSettle();
    await t.tap(find.byKey(Key(key)));
    await t.pumpAndSettle();
  }

  Future<void> Function(WidgetTester) open(String section, List<String> keys, {required bool desk}) => (t) async {
    await t.pumpAndSettle();
    if (!desk) await tapKey(t, 'tab-more');
    final item = find.byKey(Key(section));
    if (item.evaluate().isEmpty) {
      await t.scrollUntilVisible(item, 120, scrollable: find.byType(Scrollable).last);
    }
    await tapKey(t, section);
    for (final k in keys) {
      await tapKey(t, k);
    }
  };

  testWidgets('capture home blocks', skip: !shotsEnabled, (t) async {
    for (final (suffix, size, mode) in [
      ('wide-light', wide, ThemeMode.light),
      ('wide-dark', wide, ThemeMode.dark),
      ('phone-light', phone, ThemeMode.light),
    ]) {
      await t.pumpWidget(const SizedBox());
      await captureScreen(t, 'blocks-$suffix', KeyedSubtree(key: ValueKey(suffix), child: shell()),
          logical: size, mode: mode, settle: open('tab-home-screen', [], desk: size == wide));
    }
  });

  // The shell derives the marketing center from the HTTP banner client only, so a fake one is shown outside the shell:
  // the content area of the 1440x900 frame (sidebar 256, top bar 64) and a phone with its header and a tab bar space.
  Widget marketing({required bool desk}) => Builder(
    builder: (context) => Scaffold(
      appBar: desk ? null : controlPhoneBar(context, title: 'Маркетинг'),
      bottomNavigationBar: desk ? null : const SizedBox(height: 80),
      body: ShellTitle(child: MarketingScreen(api: FakeBanners(), center: FakeCenter(), promoEdit: FakePromos())),
    ),
  );

  for (final (name, keys) in <(String, List<String>)>[
    ('dashboard', []),
    ('promos', ['mkt-tab-2']),
    ('campaigns', ['mkt-tab-3']),
  ]) {
    testWidgets('capture $name', skip: !shotsEnabled, (t) async {
      for (final (suffix, size, mode) in [
        ('wide-light', const Size(1184, 836), ThemeMode.light),
        ('wide-dark', const Size(1184, 836), ThemeMode.dark),
        ('phone-light', phone, ThemeMode.light),
      ]) {
        await t.pumpWidget(const SizedBox());
        await captureScreen(t, '$name-$suffix', KeyedSubtree(key: ValueKey('$name$suffix'), child: marketing(desk: size != phone)),
            logical: size, mode: mode, settle: (t) async {
          await t.pumpAndSettle();
          for (final k in keys) {
            await tapKey(t, k);
          }
        });
      }
    });
  }

  testWidgets('capture campaigns with the operations layer', skip: !shotsEnabled, (t) async {
    for (final (suffix, size) in [('wide-light', const Size(1184, 836)), ('phone-light', phone)]) {
      await t.pumpWidget(const SizedBox());
      await captureScreen(
        t,
        'campaigns-ops-$suffix',
        Scaffold(body: ShellTitle(child: MarketingScreen(key: UniqueKey(), api: FakeBanners(), center: OpsServer().center()))),
        logical: size,
        settle: (t) async {
          await t.pumpAndSettle();
          await tapKey(t, 'mkt-tab-3');
        },
      );
    }
  });
}
