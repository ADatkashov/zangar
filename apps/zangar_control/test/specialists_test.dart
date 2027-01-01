import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/ui/specialists_screen.dart';
import 'package:zangar_control/ui/specialist_history.dart';
import 'package:zangar_control/orders/orders_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'onboarding_test.dart' show FakePartners;
import 'orders_test.dart' show FakeOrders;

Future<void> _pump(WidgetTester t, FakePartners api, [FakeOrders? orders]) async {
  t.view.physicalSize = const Size(800, 1600);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.localesTestValue = [const Locale('ru')];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  await t.pumpWidget(
    MaterialApp(
      theme: zangarLightTheme(),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: SpecialistsScreen(api: api, orders: orders ?? FakeOrders()),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  for (final (language, width, mode) in [
    ('ru', 320.0, ThemeMode.light),
    ('kk', 768.0, ThemeMode.dark),
    ('en', 1440.0, ThemeMode.light),
  ]) {
    testWidgets('history paginates at $width in $language / $mode', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(width, 1000);
      addTearDown(t.view.reset);
      final api = FakeOrders();
      for (var i = 1; i <= 9; i++) {
        api.extra.add(
          ControlOrder(
            id: 'order-$i',
            orderNumber: 'Z-10000$i',
            status: 'completed',
            specialistId: 'sp2',
            serviceTitle: 'Service $i',
            partnerName: 'Partner',
            slot: DateTime(2026, 1, i),
            street: '',
            apartment: '',
            createdAt: DateTime(2026, 1, i),
          ),
        );
      }
      await t.pumpWidget(
        MaterialApp(
          locale: Locale(language),
          supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: zangarLightTheme(),
          darkTheme: zangarDarkTheme(),
          themeMode: mode,
          home: SpecialistHistory(api: api, specialist: FakePartners().globalItems.last, onBack: () {}),
        ),
      );
      await t.pumpAndSettle();
      expect(find.textContaining('Service 1'), findsOneWidget);
      expect(find.textContaining('Service 9'), findsNothing);
      final next = find.byIcon(Icons.chevron_right);
      await t.ensureVisible(next);
      await t.pumpAndSettle();
      await t.tap(next);
      await t.pumpAndSettle();
      expect(find.textContaining('Service 9'), findsOneWidget);
      expect(api.calls, ['specialist:sp2']);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('history keeps the selected specialist, switches status and supports return', (t) async {
    final orders = FakeOrders()..extra.add(FakeOrders.orderWithPoint);
    await _pump(t, FakePartners(), orders);
    await t.tap(find.byKey(const Key('specialist-sp2')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('sp-open-history')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('sp-open-history')));
    await t.pumpAndSettle();
    expect(find.text('Заказов нет'), findsOneWidget);
    await t.tap(find.byKey(const Key('history-completed-false')));
    await t.pumpAndSettle();
    expect(find.textContaining('Электрик'), findsOneWidget);
    await t.enterText(find.byKey(const Key('history-search')), 'no match');
    await t.pumpAndSettle();
    expect(find.text('Заказов нет'), findsOneWidget);
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('specialist-sp2')), findsOneWidget);
  });

  testWidgets('global list: KPI, search, linked filter, dialog verify/link actions', (t) async {
    final api = FakePartners();
    final orders = FakeOrders()..extra.add(FakeOrders.orderWithPoint);
    await _pump(t, api, orders);
    expect(find.byKey(const Key('kpi-sp-total')), findsOneWidget);
    expect(find.byKey(const Key('specialist-sp1')), findsOneWidget);
    expect(find.byKey(const Key('specialist-sp2')), findsOneWidget);

    Future<void> link(String option) async {
      await t.tap(find.byKey(const Key('sp-filter-link')));
      await t.pumpAndSettle();
      await t.tap(find.text(option).last);
      await t.pumpAndSettle();
    }

    await link('Привязан');
    expect(find.byKey(const Key('specialist-sp1')), findsOneWidget);
    expect(find.byKey(const Key('specialist-sp2')), findsNothing);
    await link('Все');

    await t.enterText(find.byKey(const Key('sp-search')), 'айдос');
    await t.pumpAndSettle();
    expect(find.byKey(const Key('specialist-sp1')), findsOneWidget);
    expect(find.byKey(const Key('specialist-sp2')), findsNothing);

    await t.enterText(find.byKey(const Key('sp-search')), '');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('specialist-sp2')));
    await t.pumpAndSettle();
    expect(find.text('Специалист'), findsOneWidget);
    expect(find.byKey(const Key('sp-history-order-o2')), findsOneWidget);
    expect(find.byKey(const Key('sp-schedule-day-1')), findsOneWidget);
    expect(find.textContaining('09:00–18:00'), findsOneWidget);

    // Verify documents via the existing control endpoint.
    await t.tap(find.byKey(const Key('sp-verify-sp2')));
    await t.pumpAndSettle();
    expect(api.verificationCalls, ['sp2:true']);

    // Link a Pro account by Keycloak subject.
    await t.ensureVisible(find.byKey(const Key('sp-link-subject')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('sp-link-subject')), 'pro-subject-1');
    t.widget<FilledButton>(find.byKey(const Key('sp-link-btn'))).onPressed!();
    await t.pumpAndSettle();
    expect(api.calls, ['link:p1:sp2:pro-subject-1']);
    expect(orders.calls, ['specialist:sp2']);
  });

  testWidgets('empty global list shows the empty state', (t) async {
    final api = FakePartners()..globalItems = [];
    await _pump(t, api);
    expect(find.byKey(const Key('sp-empty')), findsOneWidget);
  });
}
