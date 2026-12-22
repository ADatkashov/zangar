import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/ui/clients_screen.dart';
import 'package:zangar_control/ui/specialists_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'clients_test.dart' show FakeClients;
import 'onboarding_test.dart' show FakePartners;
import 'orders_test.dart' show FakeOrders;

Future<void> _pump(WidgetTester t, double width, Widget home) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = Size(width, 1000);
  addTearDown(t.view.reset);
  t.platformDispatcher.localesTestValue = [const Locale('en')];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  await t.pumpWidget(MaterialApp(
    theme: zangarLightTheme(),
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: home,
  ));
  await t.pumpAndSettle();
}

void main() {
  for (final (width, titleShown) in [(390.0, false), (1200.0, true)]) {
    testWidgets('specialists in-page title hidden on compact, subtitle wraps (width $width)', (t) async {
      await _pump(t, width, SpecialistsScreen(api: FakePartners(), orders: FakeOrders()));
      expect(find.text('Specialists'), titleShown ? findsOneWidget : findsNothing);
      expect(t.widget<Text>(find.byKey(const Key('sp-subtitle'))).maxLines, 2);
      expect(t.takeException(), isNull);
    });

    testWidgets('clients in-page title hidden on compact, subtitle wraps (width $width)', (t) async {
      await _pump(t, width, ClientsScreen(api: FakeClients()));
      expect(find.text('Client list'), titleShown ? findsOneWidget : findsNothing);
      expect(t.widget<Text>(find.byKey(const Key('cli-subtitle'))).maxLines, 2);
      expect(t.takeException(), isNull);
    });
  }
}
