import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_pro/app.dart';
import 'package:zangar_pro/shell/app_settings.dart';
import 'package:zangar_pro/shell/pro_shell.dart';
import 'package:zangar_pro/ui/schedule_screen.dart';
import 'package:zangar_pro/ui/work_schedule_screen.dart';

import 'support/fake_jobs.dart';

void main() {
  testWidgets('no block under Help; the read-only work schedule opens from the Schedule tab and back returns there', (t) async {
    t.view.physicalSize = const Size(411, 890);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final api = FakeApi([]);
    await t.pumpWidget(
      MaterialApp(
        theme: proLightTheme(),
        locale: const Locale('ru'),
        supportedLocales: const [Locale('ru')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: ProShell(api: api, settings: AppSettings(), onSignOut: () {}),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('tab-profile')));
    await t.pumpAndSettle();
    expect(find.text('Отзывы и рейтинг'), findsOneWidget);
    for (final gone in ['profile-schedule', 'profile-notifications', 'profile-language', 'profile-theme', 'profile-disputes', 'profile-support', 'profile-about', 'sign-out']) {
      expect(find.byKey(Key(gone)), findsNothing, reason: 'the frame has nothing under Help');
    }
    await t.tap(find.byKey(const Key('tab-schedule')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('open-work-schedule')));
    await t.tap(find.byKey(const Key('open-work-schedule')));
    await t.pumpAndSettle();
    expect(find.byType(WorkScheduleScreen), findsOneWidget);

    await t.tap(find.byTooltip(MaterialLocalizations.of(t.element(find.byType(WorkScheduleScreen))).backButtonTooltip));
    await t.pumpAndSettle();
    expect(find.byType(WorkScheduleScreen), findsNothing);

    expect(t.widget<ScheduleScreen>(find.byType(ScheduleScreen)).initialMode, 'day');
  });
}
