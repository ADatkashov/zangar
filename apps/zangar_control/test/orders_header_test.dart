import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/ui/orders_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'orders_test.dart' show FakeOrders;

Widget _app(
  Size size, {
  ThemeMode mode = ThemeMode.light,
  Locale locale = const Locale('ru'),
}) => MaterialApp(
  locale: locale,
  supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  theme: zangarLightTheme(),
  darkTheme: zangarDarkTheme(),
  themeMode: mode,
  home: MediaQuery(
    data: MediaQueryData(size: size),
    child: OrdersScreen(api: FakeOrders()),
  ),
);

void main() {
  testWidgets(
    'compact: subtitle shown, in-page title hidden, wraps to 2 lines',
    (t) async {
      t.view.physicalSize = const Size(360, 800);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(_app(const Size(360, 800)));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('orders-subtitle')), findsOneWidget);
      expect(find.text('Мониторинг заказов'), findsNothing);
      final text = t.widget<Text>(find.byKey(const Key('orders-subtitle')));
      expect(text.maxLines, 2);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('wide dark: title and subtitle both shown', (t) async {
    t.view.physicalSize = const Size(1280, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(_app(const Size(1280, 900), mode: ThemeMode.dark));
    await t.pumpAndSettle();
    expect(find.text('Мониторинг заказов'), findsOneWidget);
    expect(find.byKey(const Key('orders-subtitle')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  for (final (code, title) in [
    ('kk', 'Тапсырыстар мониторингі'),
    ('en', 'Orders monitoring'),
  ]) {
    testWidgets('wide $code: localized title', (t) async {
      t.view.physicalSize = const Size(1280, 900);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(_app(const Size(1280, 900), locale: Locale(code)));
      await t.pumpAndSettle();
      expect(find.text(title), findsOneWidget);
    });
  }
}
