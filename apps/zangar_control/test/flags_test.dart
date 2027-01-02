import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/flags/flags_screen.dart';
import 'package:zangar_control/flags/platform_flags.dart';
import 'package:zangar_control/shell/app_settings.dart';
import 'package:zangar_control/shell/control_shell.dart';
import 'package:zangar_design/zangar_design.dart';

import 'onboarding_test.dart' show FakePartners;
import 'support/flags_fake.dart';
import 'support_test.dart' show FakeSupport;
import 'ui_test.dart' show FakeApi, dispute;

Widget app(Widget home) => MaterialApp(
      theme: zangarLightTheme(),
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: home,
    );

Future<void> screen(WidgetTester t, PlatformFlags flags, {required bool canChange}) async {
  await flags.load();
  await t.pumpWidget(app(Scaffold(body: FlagsScreen(flags: flags, canChange: canChange))));
  await t.pumpAndSettle();
}

void main() {
  test('the section needs a flag service the token may read; an outage keeps it', () async {
    for (final (status, available) in [(200, true), (404, false), (403, false), (502, true)]) {
      final flags = PlatformFlags(FakeFlags(status: status).api);
      await flags.load();
      expect(flags.available, available, reason: '$status');
      flags.reset();
      expect(flags.available, isFalse);
    }
  });

  testWidgets('a switch asks first and then writes through the audited endpoint', (t) async {
    final fake = FakeFlags();
    await screen(t, PlatformFlags(fake.api), canChange: true);
    expect(find.textContaining('beauty.enabled'), findsOneWidget);
    await t.tap(find.byKey(const Key('flag-beauty.enabled')));
    await t.pumpAndSettle();
    await t.tap(find.text('Отмена'));
    await t.pumpAndSettle();
    expect(fake.writes, isEmpty);
    await t.tap(find.byKey(const Key('flag-beauty.enabled')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('flag-confirm')));
    await t.pumpAndSettle();
    expect(fake.writes, ['PUT /api/v1/control/feature-flags/beauty.enabled false']);
    expect(t.widget<SwitchListTile>(find.byKey(const Key('flag-beauty.enabled'))).value, isFalse);
  });

  testWidgets('without the permission the switches are disabled', (t) async {
    await screen(t, PlatformFlags(FakeFlags().api), canChange: false);
    expect(t.widget<SwitchListTile>(find.byKey(const Key('flag-home_services.enabled'))).onChanged, isNull);
  });

  testWidgets('the console lists Feature Flags only when the service answers', (t) async {
    t.view.physicalSize = const Size(1440, 1000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    for (final (status, matcher) in [(200, findsOneWidget), (404, findsNothing)]) {
      final flags = PlatformFlags(FakeFlags(status: status).api);
      await flags.load();
      await t.pumpWidget(app(ControlShell(
        key: ValueKey(status),
        api: FakeApi([dispute()]),
        partners: FakePartners(),
        support: FakeSupport(),
        settings: AppSettings(),
        onSignOut: () {},
        flags: flags,
      )));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('tab-flags')), matcher);
    }
  });
}
