import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/shell/app_settings.dart';
import 'package:zangar_control/ui/access_denied_screen.dart';
import 'package:zangar_control/shell/control_shell.dart';

import 'catalog_test.dart' show FakeCatalog;
import 'onboarding_test.dart' show FakePartners;
import 'orders_test.dart' show FakeOrders;
import 'support/shot.dart';
import 'support_test.dart' show FakeSupport;
import 'ui_test.dart' show FakeApi, dispute;

/// Visual captures of the Control shell against design/home-services/control
/// (canvas 1672x941, logical 1440x900). Opt-in: skipped unless ZANGAR_SHOTS,
/// ZANGAR_FONTS and ZANGAR_DESIGN_FONTS are set (see test/support/shot.dart).
Widget _shell() => ControlShell(
      api: FakeApi([dispute()]),
      partners: FakePartners(),
      support: FakeSupport(),
      catalog: FakeCatalog(),
      orders: FakeOrders(),
      settings: AppSettings(),
      onSignOut: () {},
    );

Future<void> Function(WidgetTester) _go(String key) => (WidgetTester t) async {
      await t.tap(find.byKey(Key(key)));
      await t.pumpAndSettle();
    };

void main() {
  testWidgets('capture overview', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ctrl-overview-light', _shell());
  });

  testWidgets('capture overview dark', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ctrl-overview-dark', _shell(), mode: ThemeMode.dark);
  });

  testWidgets('capture orders', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ctrl-orders-light', _shell(), settle: _go('tab-orders'));
  });

  testWidgets('capture finance blocked', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ctrl-finance-light', _shell(), settle: _go('tab-finance'));
  });

  testWidgets('capture disputes', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ctrl-disputes-light', _shell(), settle: _go('tab-disputes-support'));
  });

  testWidgets('capture access denied', skip: !shotsEnabled, (t) async {
    await captureScreen(
      t,
      'ctrl-access-denied-light',
      AccessDeniedScreen(onHome: () {}, onSettings: () {}),
    );
  });

  testWidgets('capture overview kk', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ctrl-overview-kk', _shell(), locale: const Locale('kk'));
  });
}
