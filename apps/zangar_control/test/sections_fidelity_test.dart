import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/catalog/catalog_api.dart';
import 'package:zangar_control/partners/partners_api.dart';
import 'package:zangar_control/shell/control_destination.dart';
import 'package:zangar_control/shell/destination_router.dart';
import 'package:zangar_control/ui/business_screen.dart';
import 'package:zangar_control/ui/clients_screen.dart';
import 'package:zangar_control/ui/people_v31.dart' show PLine;
import 'package:zangar_design/zangar_design.dart';

import 'clients_test.dart' show FakeClients;
import 'companies_test.dart' show FakeCompanies;

Future<void> _pump(WidgetTester t, Widget home) async {
  t.view.physicalSize = const Size(360 * 3, 780 * 3);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  t.platformDispatcher.localesTestValue = [const Locale('en')];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  await t.pumpWidget(
    MaterialApp(
      theme: zangarLightTheme(),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: home,
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  testWidgets('clients phone: the «Все» chip over flat rows, no search, filters or totals (9615:422191)', (t) async {
    final api = FakeClients()
      ..items = [const ClientRow(subject: 'u1', displayName: 'A', orders: 1, firstOrderAt: null, lastOrderAt: null)];
    await _pump(t, ClientsScreen(api: api));
    expect(find.byKey(const Key('clients-all')), findsOneWidget);
    expect(find.byKey(const Key('client-u1')), findsOneWidget);
    for (final k in ['clients-search', 'clients-filters-toggle', 'kpi-clients-total', 'clients-shown']) {
      expect(find.byKey(Key(k)), findsNothing, reason: k);
    }
    expect(t.takeException(), isNull);
  });

  testWidgets('company card is a full page with Back, not a dialog', (t) async {
    final api = FakeCompanies()..items = [const Partner(id: 'p1', name: 'Master', servicesCount: 1)];
    await _pump(t, BusinessScreen(partners: api));
    await t.tap(find.byKey(const Key('company-p1')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('company-card')), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(BackButton), findsOneWidget);
  });

  testWidgets('phone company card keeps the phone row, with a dash when there is none (127:252077)', (t) async {
    final api = FakeCompanies()..items = [const Partner(id: 'p1', name: 'Master', servicesCount: 1)];
    await _pump(t, BusinessScreen(partners: api));
    await t.tap(find.byKey(const Key('company-p1')));
    await t.pumpAndSettle();
    final row = find.ancestor(of: find.text('Phone'), matching: find.byType(PLine));
    expect(t.widget<PLine>(row).value, '—');
  });

  test('order route name matches the deep-link destination used for dedupe', () {
    expect(
      ControlDestination.orderRoute('o1').name,
      DestinationRouter.keyOf(const ControlDestination(ControlDestinationKind.order, 'o1')),
    );
  });
}
