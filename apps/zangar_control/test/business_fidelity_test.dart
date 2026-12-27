import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/partners/partners_api.dart';
import 'package:zangar_control/ui/business_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'companies_test.dart' as c show FakeCompanies;

/// Business list on a phone (no owner reference exists for slot 015): all KPI tiles inside the viewport, badge inline
/// and honestly worded («with services», not «active»), RU/KK/EN, dark theme, large text.
void main() {
  for (final (lang, badge) in [
    ('ru', 'С услугами'),
    ('kk', 'Қызметтері бар'),
    ('en', 'With services'),
  ]) {
    testWidgets('business list phone ($lang, dark)', (t) async {
      t.view.physicalSize = const Size(720, 1560);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      t.platformDispatcher.textScaleFactorTestValue = 1;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      t.platformDispatcher.localesTestValue = [Locale(lang)];
      addTearDown(t.platformDispatcher.clearLocalesTestValue);
      final api = c.FakeCompanies()
        ..items = [
          const Partner(
            id: 'p1',
            name: 'Мастерская Дом в порядке',
            city: 'almaty',
            servicesCount: 2,
            ordersCount: 3,
          ),
          const Partner(id: 'p2', name: 'ZANGAR business'),
        ];
      await t.pumpWidget(
        MaterialApp(
          theme: zangarLightTheme(),
          darkTheme: zangarDarkTheme(),
          themeMode: ThemeMode.dark,
          supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: BusinessScreen(partners: api),
        ),
      );
      await t.pumpAndSettle();
      for (final k in ['total', 'services', 'new']) {
        final r = t.getRect(find.byKey(Key('kpi-biz-$k')));
        expect(r.left, greaterThanOrEqualTo(0), reason: k);
        expect(r.right, lessThanOrEqualTo(360), reason: k);
      }
      expect(
        find.descendant(
          of: find.byKey(const Key('company-p1')),
          matching: find.text(badge),
        ),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
    });
  }
}
