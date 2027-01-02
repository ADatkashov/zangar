import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/shell/app_settings.dart';
import 'package:zangar_control/shell/profile_screen.dart';
import 'package:zangar_control/ui/business_screen.dart';
import 'package:zangar_control/ui/queue_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'companies_test.dart' show FakeCompanies;
import 'ui_test.dart' show FakeApi;

/// DEV capture showed the in-page title duplicating the shell AppBar title on phones and subtitles cut to one line.
Future<void> _pump(WidgetTester t, Widget home, Size size) async {
  t.platformDispatcher.localesTestValue = [const Locale('en')];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  t.view.devicePixelRatio = 2;
  t.view.physicalSize = size * 2;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: zangarLightTheme(),
      locale: const Locale('en'),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: home,
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  testWidgets(
    'compact: Business page has no duplicate title and its subtitle wraps instead of ellipsizing',
    (t) async {
      await _pump(
        t,
        BusinessScreen(partners: FakeCompanies()),
        const Size(360, 780),
      );
      expect(find.text('Companies'), findsOneWidget); // the segment chip only; a page title would make it two
      final sub = t.widget<Text>(find.byKey(const Key('biz-subtitle')));
      expect(sub.maxLines, 2);
      expect(
        find.text('Partner companies and onboarding applications'),
        findsOneWidget,
      );
    },
  );

  testWidgets('wide: Business page keeps its own title', (t) async {
    await _pump(
      t,
      BusinessScreen(partners: FakeCompanies()),
      const Size(1280, 800),
    );
    expect(find.text('Companies'), findsNWidgets(2)); // title and segment chip
  });

  testWidgets(
    'compact: Settings page has no second title (the shell AppBar carries it)',
    (t) async {
      await _pump(
        t,
        ProfileScreen(settings: AppSettings(), onSignOut: () {}),
        const Size(360, 780),
      );
      expect(find.text('Settings'), findsNothing);
      expect(find.byType(AppBar), findsNothing);
    },
  );

  testWidgets('wide: Settings page keeps its AppBar title', (t) async {
    await _pump(
      t,
      ProfileScreen(settings: AppSettings(), onSignOut: () {}),
      const Size(1280, 800),
    );
    expect(find.text('Settings'), findsOneWidget);
  });

  testWidgets('compact: disputes subtitle may wrap to two lines', (t) async {
    await _pump(
      t,
      QueueScreen(api: FakeApi([]), onSignOut: () {}),
      const Size(360, 780),
    );
    final sub = t.widget<Text>(
      find.text('Manage disputes between customers, partners and specialists'),
    );
    expect(sub.maxLines, 2);
  });
}
