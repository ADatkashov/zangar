import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/shell/control_phone_nav.dart';
import 'package:zangar_control/ui/settings/settings_common.dart';
import 'package:zangar_design/zangar_design.dart';

void main() {
  final nav = ControlPhoneNav(
    tabs: [ControlPhoneTab(key: const Key('tab-more'), glyph: null, label: 'More', active: true)],
    onSelected: (_) {},
  );

  Future<void> open(WidgetTester t, {required bool nested}) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final navigator = GlobalKey<NavigatorState>();
    Widget host(Widget body) => Scaffold(body: body, bottomNavigationBar: nav);
    final root = Navigator(
      key: nested ? navigator : null,
      onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => const SizedBox()),
    );
    await t.pumpWidget(
      MaterialApp(
        theme: zangarLightTheme(),
        navigatorKey: nested ? null : navigator,
        home: host(nested ? root : const SizedBox()),
      ),
    );
    navigator.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsChrome(nav: nav, bell: null, child: const SettingsPage(title: 'Integrations', children: [])),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets('a settings page inside the shell does not draw the bottom tabs twice', (t) async {
    await open(t, nested: true);
    expect(find.byType(ControlPhoneNav), findsOneWidget);
  });

  testWidgets('a settings page over the shell brings the bottom tabs itself', (t) async {
    await open(t, nested: false);
    expect(find.byType(ControlPhoneNav), findsOneWidget);
    expect(find.text('Integrations'), findsOneWidget);
  });
}
