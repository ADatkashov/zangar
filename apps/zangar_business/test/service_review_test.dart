import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_business/ui/service_categories_screen.dart';
import 'package:zangar_business/ui/service_details_screen.dart';
import 'package:zangar_business/ui/services_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'service_fixtures.dart';

/// Behaviour changed by the 2026-12-24 services review (refs 33, 39, 40, 46).
Future<void> _pump(WidgetTester t, Widget home) async {
  t.view.physicalSize = const Size(1024, 2400);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
    theme: zangarLightTheme(),
    locale: const Locale('ru'),
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: home,
  ));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('list card shows the order count of the stats endpoint, a dash when it fails', (t) async {
    final api = FakeServices([offer()])..statsError = StateError('down');
    await _pump(t, ServicesScreen(api: api));
    expect(t.widget<Text>(find.byKey(const Key('service-orders-o1'))).data, startsWith('— заказов'));
  });

  testWidgets('a service held for moderation is not reported as published', (t) async {
    final held = offer(moderation: 'pending');
    await _pump(t, ServicePublishedScreen(api: FakeServices([held]), offer: held));
    expect(find.text('Услуга отправлена на модерацию'), findsOneWidget);
    expect(find.textContaining('прошла проверку'), findsNothing);
    expect(find.text('Активна'), findsNothing);
  });

  testWidgets('details menu opens the status screen', (t) async {
    final row = offer();
    await _pump(t, ServiceDetailsScreen(api: FakeServices([row]), offer: row));
    await t.tap(find.byKey(const Key('svc-details-menu')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('svc-details-menu-status')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('service-status-screen')), findsOneWidget);
  });

  testWidgets('archived offers are not counted or listed in a category', (t) async {
    final api = FakeServices([offer(), offer(id: 'o2', archived: true, active: false)]);
    await _pump(t, CategoryServicesScreen(api: api, categoryId: null, title: 'Без категории'));
    expect(find.byKey(const Key('category-service-o1')), findsOneWidget);
    expect(find.byKey(const Key('category-service-o2')), findsNothing);
  });
}
