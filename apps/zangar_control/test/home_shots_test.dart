import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/shell/app_settings.dart';
import 'package:zangar_control/shell/control_shell.dart';

import 'marketing_test.dart' show FakeBanners;
import 'onboarding_test.dart' show FakePartners;
import 'support/home_fakes.dart';
import 'support/shot.dart';
import 'support_test.dart' show FakeSupport;
import 'ui_test.dart' show FakeApi;

/// Opt-in design captures of «Home screen management» (ZANGAR_SHOTS, ZANGAR_FONTS, ZANGAR_DESIGN_FONTS).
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

  Future<void> Function(WidgetTester) open(List<String> keys, {bool wideLayout = false}) => (t) async {
    await t.pumpAndSettle();
    if (!wideLayout) await tapKey(t, 'tab-more');
    final item = find.byKey(const Key('tab-home-screen'));
    if (item.evaluate().isEmpty) {
      await t.scrollUntilVisible(item, 120, scrollable: find.descendant(of: find.byKey(const Key('control-sidebar')), matching: find.byType(Scrollable)).first);
    }
    await tapKey(t, 'tab-home-screen');
    for (final k in keys) {
      await tapKey(t, k);
    }
  };

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('capture home management ${mode.name}', skip: !shotsEnabled, (t) async {
      for (final (name, keys) in [
        ('blocks', <String>[]),
        ('blocks-period', ['home-period-banners']),
        ('banners', ['home-tab-banners']),
        ('collections', ['home-tab-collections']),
        ('collection-form', ['home-tab-collections', 'home-collection-c1']),
        ('offers', ['home-tab-offers']),
        ('offer-form', ['home-tab-offers', 'home-offer-o1']),
      ]) {
        await t.pumpWidget(const SizedBox());
        await captureScreen(t, '$name-phone-${mode.name}', KeyedSubtree(key: ValueKey(name), child: shell()),
            logical: phone, mode: mode, settle: open(keys));
      }
      await t.pumpWidget(const SizedBox());
      await captureScreen(t, 'blocks-wide-${mode.name}', shell(), logical: wide, mode: mode, settle: open([], wideLayout: true));
      await t.pumpWidget(const SizedBox());
      await captureScreen(t, 'banners-wide-${mode.name}', KeyedSubtree(key: const ValueKey('banners-wide'), child: shell()), logical: wide, mode: mode, settle: open(['home-tab-banners'], wideLayout: true));
    });
  }
}
