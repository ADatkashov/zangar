import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/ui/catalog_category_form.dart';
import 'package:zangar_design/zangar_design.dart';

import 'catalog_test.dart' show FakeCatalog;

Future<void> _open(WidgetTester t, Size size) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: zangarLightTheme(),
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Builder(
        builder: (context) => Center(
          child: TextButton(onPressed: () => showCategoryForm(context, FakeCatalog(), null), child: const Text('open')),
        ),
      ),
    ),
  );
  await t.tap(find.text('open'));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('a wide screen gets the dialog of 127:251871, Cancel closes it', (t) async {
    await _open(t, const Size(1440, 900));
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.text('Название (русский)'), findsOneWidget);
    await t.tap(find.text('Отмена'));
    await t.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
  });
  testWidgets('a phone keeps the full page', (t) async {
    await _open(t, const Size(390, 844));
    expect(find.byType(Dialog), findsNothing);
    expect(find.byKey(const Key('cat-save')), findsOneWidget);
  });
}
