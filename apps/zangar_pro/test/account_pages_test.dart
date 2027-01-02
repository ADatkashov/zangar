import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_pro/app.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/shell/app_settings.dart';
import 'package:zangar_pro/shell/pro_shell.dart';
import 'package:zangar_pro/ui/dashboard_screen.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import 'support/fake_jobs.dart' show FakeApi;

/// Refs 5, 8, 9: the account states are full-screen pages (no app bar, no tab bar) and stay readable
/// at 320 dp / 200 % text in every theme.
Future<void> _boot(WidgetTester t, FakeApi api, {Size size = const Size(400, 800), double scale = 1, Brightness b = Brightness.light}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  await t.pumpWidget(
    MaterialApp(
      theme: proLightTheme(),
      darkTheme: proDarkTheme(),
      themeMode: b == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: ProShell(api: api, settings: AppSettings(), onSignOut: () {}),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  final cases = {
    'account-waiting': 'not_a_specialist',
    'account-deactivated': 'specialist_deactivated',
    'account-restricted': 'account_restricted',
  };
  // ref 6 has its own overflow test below (needs the accept flow first)
  for (final e in cases.entries) {
    testWidgets('${e.key}: full screen without shell bars', (t) async {
      await _boot(t, FakeApi([])..meError = JobsApiException(403, e.value));
      expect(find.byKey(Key(e.key)), findsOneWidget);
      expect(find.byKey(const Key('tab-orders')), findsNothing, reason: 'no tab bar');
      expect(find.byKey(const Key('open-notifications')), findsNothing, reason: 'no app bar');
    });
    testWidgets('${e.key}: 320 dp, 200 % text, dark lays out without overflow', (t) async {
      await _boot(t, FakeApi([])..meError = JobsApiException(403, e.value), size: const Size(320, 640), scale: 2, b: Brightness.dark);
      expect(find.byKey(Key(e.key)), findsOneWidget);
      expect(tester(t), isNull);
    });
  }

  testWidgets('linked success: 320 dp, 200 % text, dark lays out without overflow', (t) async {
    final api = FakeApi([])
      ..meError = const JobsApiException(403, 'not_a_specialist')
      ..acceptClearsError = true;
    await _boot(t, api, size: const Size(320, 640), scale: 2, b: Brightness.dark);
    await t.ensureVisible(find.byKey(const Key('account-waiting-check')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('account-waiting-check')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('linked-success')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('leaving the waiting state brings the tab bar back', (t) async {
    final api = FakeApi([])
      ..meError = const JobsApiException(403, 'not_a_specialist')
      ..acceptClearsError = true;
    await _boot(t, api);
    expect(find.byKey(const Key('tab-orders')), findsNothing);
    await t.ensureVisible(find.byKey(const Key('account-waiting-check')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('account-waiting-check')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('account-waiting')), findsNothing);
    // ref 6: the success page is full screen as well, the bars return after "continue"
    expect(find.byKey(const Key('linked-success')), findsOneWidget);
    expect(find.byKey(const Key('tab-orders')), findsNothing);
    await t.ensureVisible(find.byKey(const Key('linked-continue')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('linked-continue')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('linked-success')), findsNothing);
    expect(find.byKey(const Key('tab-orders')), findsOneWidget);
  });

  testWidgets('a second reload does not bring the bars back under the success page', (t) async {
    final api = FakeApi([])
      ..meError = const JobsApiException(403, 'not_a_specialist')
      ..acceptClearsError = true;
    await _boot(t, api);
    await t.ensureVisible(find.byKey(const Key('account-waiting-check')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('account-waiting-check')));
    await t.pumpAndSettle();
    await t.widget<RealtimeRefresh>(find.descendant(
      of: find.byType(DashboardScreen),
      matching: find.byType(RealtimeRefresh),
    ).first).onRefresh();
    await t.pumpAndSettle();
    expect(find.byKey(const Key('linked-success')), findsOneWidget);
    expect(find.byKey(const Key('tab-orders')), findsNothing);
  });

  testWidgets('«check again» that finds no company says the account is not linked', (t) async {
    final api = FakeApi([])..meError = const JobsApiException(403, 'not_a_specialist');
    await _boot(t, api);
    expect(find.text('Ожидание подключения'), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('account-waiting-check')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('account-waiting-check')));
    await t.pumpAndSettle();
    expect(find.text('Аккаунт мастера не привязан'), findsOneWidget);
  });
}

Object? tester(WidgetTester t) => t.takeException();
