import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/orders/orders_api.dart';
import 'package:zangar_control/ui/orders_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'orders_test.dart' show FakeOrders;

void main() {
  testWidgets(
    'detail: number only in the AppBar, strip leads with the service; back pops',
    (t) async {
      t.view.physicalSize = const Size(360, 800);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final order = ControlOrder(
        id: 'o9',
        status: 'in_progress',
        serviceTitle: 'Установка смесителя',
        partnerName: 'ТОО',
        slot: DateTime(2026, 12, 8, 10),
        street: 'Абая 45',
        apartment: '',
        createdAt: DateTime(2026, 12, 7, 9),
        orderNumber: 'Z-100526',
      );
      await t.pumpWidget(
        MaterialApp(
          theme: zangarDarkTheme(),
          locale: const Locale('ru'),
          supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Builder(
            builder: (c) => TextButton(
              onPressed: () => Navigator.of(c).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      OrderDetailScreen(order: order, api: FakeOrders()),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      expect(find.text('Заказ №Z-100526'), findsOneWidget);
      expect(find.text('Z-100526'), findsNothing);
      expect(find.byKey(const Key('detail-summary-title')), findsOneWidget);
      await t.tap(find.byType(BackButton));
      await t.pumpAndSettle();
      expect(find.text('open'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
