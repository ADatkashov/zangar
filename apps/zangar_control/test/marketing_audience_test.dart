import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/admin/access.dart';
import 'package:zangar_control/admin/access_scope.dart';
import 'package:zangar_control/ui/marketing_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'marketing_test.dart' show FakeBanners;
import 'support/ops_server.dart';

Future<void> _open(WidgetTester t, OpsServer server, {Size size = const Size(1600, 2400), String lang = 'ru', double text = 1}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  t.platformDispatcher.localesTestValue = [Locale(lang)];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  t.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  final access = ControlAccess()..me = (subject: 'op', role: 'test', bootstrap: false, permissions: {'MARKETING_READ'});
  await t.pumpWidget(AccessScope(
    access: access,
    child: MaterialApp(
      theme: zangarLightTheme(),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: MarketingScreen(api: FakeBanners(), center: server.center()),
    ),
  ));
  await t.pumpAndSettle();
  await _tap(t, 'mkt-tab-14');
}

Future<void> _tap(WidgetTester t, String key) async {
  final f = find.byKey(Key(key));
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

Finder _in(String key, String text) => find.descendant(of: find.byKey(Key(key)), matching: find.textContaining(text));

void main() {
  testWidgets('choosing an audience shows its counts and segments; small groups stay hidden', (t) async {
    final server = OpsServer();
    await _open(t, server);
    expect(_in('audience-people', '120'), findsOneWidget);
    expect(_in('audience-consented', '40'), findsOneWidget);
    expect(find.byKey(const Key('audience-no-segments')), findsOneWidget);
    await _tap(t, 'audience-PRO');
    expect(_in('audience-people', '25'), findsOneWidget);
    expect(_in('audience-consented', 'меньше 10'), findsOneWidget);
    expect(_in('audience-seg-seg-pro', '15'), findsOneWidget);
    await _tap(t, 'audience-BUSINESS');
    expect(_in('audience-people', 'меньше 10'), findsOneWidget);
    expect(server.calls.where((c) => !c.startsWith('GET ')), isEmpty);
  });

  testWidgets('a failed read offers a retry', (t) async {
    final server = OpsServer()..fail['GET /audiences'] = (500, 'internal');
    await _open(t, server, lang: 'en');
    expect(find.byKey(const Key('audience-count-error')), findsOneWidget);
    server.fail.clear();
    await t.tap(find.text('Retry').first);
    await t.pumpAndSettle();
    expect(_in('audience-people', '120'), findsOneWidget);
  });

  testWidgets('lays out on a narrow screen with large text in Kazakh', (t) async {
    await _open(t, OpsServer(), size: const Size(360, 900), lang: 'kk', text: 2);
    expect(t.takeException(), isNull);
  });
}
