import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/admin/access.dart';
import 'package:zangar_control/catalog/catalog_api.dart';
import 'package:zangar_control/orders/orders_api.dart';
import 'package:zangar_control/partners/partners_api.dart';
import 'package:zangar_control/shell/detail_routes.dart';
import 'package:zangar_control/ui/business_screen.dart';
import 'package:zangar_control/ui/clients_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'clients_test.dart' show FakeClients;
import 'companies_test.dart' show FakeCompanies;
import 'orders_test.dart' show FakeOrders;
import 'support/admin_fakes.dart';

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
  testWidgets('clients phone: four KPI tiles inside the viewport, blocked count from the server', (t) async {
    final access = ControlAccess(
      admin: FakeAdmin(perms: {'CLIENTS_READ'}),
      directory: FakeDirectory()..blockedSubjects = {'x', 'y'},
    );
    await access.load();
    final api = FakeClients()
      ..items = [const ClientRow(subject: 'u1', displayName: 'A', orders: 1, firstOrderAt: null, lastOrderAt: null)];
    await _pump(t, ClientsScreen(api: api, access: access));
    for (final k in ['total', 'active', 'blocked', 'new']) {
      final r = t.getRect(find.byKey(Key('kpi-clients-$k')));
      expect(r.left, greaterThanOrEqualTo(0), reason: k);
      expect(r.right, lessThanOrEqualTo(360), reason: k);
    }
    expect(find.descendant(of: find.byKey(const Key('kpi-clients-blocked')), matching: find.text('2')), findsOneWidget);
    expect(find.byKey(const Key('clients-reset')), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('clients phone without directory permission shows no blocked tile', (t) async {
    final api = FakeClients()
      ..items = [const ClientRow(subject: 'u1', displayName: 'A', orders: 1, firstOrderAt: null, lastOrderAt: null)];
    await _pump(t, ClientsScreen(api: api));
    expect(find.byKey(const Key('kpi-clients-blocked')), findsNothing);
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

  test('order detail route carries the destination name used for dedupe', () {
    final order = ControlOrder(
      id: 'o1',
      status: 'pending',
      serviceTitle: 'x',
      partnerName: 'y',
      slot: DateTime(2026, 12, 10, 10),
      street: 's',
      apartment: '1',
      createdAt: DateTime(2026, 12, 9, 10),
    );
    expect(orderDetailRoute(order, FakeOrders()).settings.name, 'dest:order:o1');
  });
}
