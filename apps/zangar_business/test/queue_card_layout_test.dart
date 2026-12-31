import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/ui/queue_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'order_fixtures.dart' show FakeApi;

void main() {
  testWidgets('a long address wraps in full, without clipping or overflow', (t) async {
    t.view.physicalSize = const Size(411, 914);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    const street = 'Алматы, Учебный проезд, 12 (тестовый адрес), подъезд 3';
    final order = Order(
        id: 'o1', status: OrderStatus.pending, serviceId: 's', serviceTitle: 'Замена смесителя', slot: DateTime(2026, 12, 24, 9),
        street: street, apartment: '41', version: 1, orderNumber: 'HS-1', priceType: 'from', priceFrom: 8500, currency: 'KZT');
    await t.pumpWidget(MaterialApp(theme: zangarLightTheme(), home: QueueScreen(api: FakeApi([order]))));
    await t.pumpAndSettle();
    final details = t.widget<Text>(find.textContaining('Учебный проезд'));
    expect((details.maxLines, details.overflow), (null, null));
    expect(t.takeException(), isNull);
  });
}
