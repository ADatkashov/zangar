import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_pro/app.dart' show proLightTheme;
import 'package:zangar_pro/shell/profile_company_screen.dart';

import 'support/fake_jobs.dart';

void main() {
  testWidgets('company: the working hours row opens the read-only company schedule', (t) async {
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('ru'),
        supportedLocales: const [Locale('ru')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: proLightTheme(),
        home: ProfileCompanyScreen(api: FakeApi([])),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('company-schedule-row')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('company-schedule')), findsOneWidget);
    expect(find.text('Мой рабочий график'), findsOneWidget);
  });
}
