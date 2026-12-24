import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/orders/problem_photos.dart';
import 'package:zangar_business/ui/employee_profile_route.dart';
import 'package:zangar_business/ui/order_screen.dart';

import 'order_fixtures.dart';

class PhotoFake extends FakeApi implements ProblemPhotosApi {
  PhotoFake(super.orders);

  @override
  Future<List<String>> problemPhotos(String orderId) async {
    calls.add('problemPhotos:$orderId');
    return ['x1', 'x2'];
  }

  @override
  Future<String> problemPhotoUrl(String orderId, String photoId) async => 'http://127.0.0.1:1/$photoId';
}

Order _withPhotos(int count) => Order(
  id: 'o1',
  status: OrderStatus.confirmed,
  serviceTitle: 'Электрик',
  slot: DateTime(2026, 12, 8, 10),
  street: 'Абая 10',
  apartment: '25',
  version: 1,
  serviceId: 'svc1',
  problemPhotoCount: count,
);

Future<void> _open(WidgetTester t, FakeApi api) async {
  await pump(t, api);
  await t.tap(find.byKey(const Key('order-o1')));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('the customer problem photos are shown only when the order has them', (t) async {
    final api = PhotoFake([_withPhotos(2)]);
    await _open(t, api);
    await t.scrollUntilVisible(find.byKey(const Key('problem-photos-card')), 120);
    expect(find.text('Фото от клиента (2)'), findsOneWidget);
    expect(find.byKey(const Key('problem-photo-x1')), findsOneWidget);
    expect(find.byKey(const Key('problem-photo-x2')), findsOneWidget);
  });

  testWidgets('no photos, no block and no request', (t) async {
    final api = PhotoFake([_withPhotos(0)]);
    await _open(t, api);
    expect(find.byKey(const Key('problem-photos-card')), findsNothing);
    expect(api.calls, isNot(contains('problemPhotos:o1')));
  });

  testWidgets('order tabs separate work in progress from orders still waiting for it', (t) async {
    final api = FakeApi([
      order(OrderStatus.confirmed, id: 'w1', title: 'Ждёт'),
      order(OrderStatus.inProgress, id: 'p1', sp: 'sp1', title: 'Идёт'),
    ]);
    await pump(t, api);
    await t.ensureVisible(find.byKey(const Key('orders-filter-inWork')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('orders-filter-inWork')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('order-p1')), findsOneWidget);
    expect(find.byKey(const Key('order-w1')), findsNothing);
    await t.ensureVisible(find.byKey(const Key('orders-filter-waiting')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('orders-filter-waiting')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('order-w1')), findsOneWidget);
    expect(find.byKey(const Key('order-p1')), findsNothing);
  });

  testWidgets('replacing: the current specialist is not offered as their own replacement', (t) async {
    final api = FakeApi([order(OrderStatus.assigned, sp: 'sp1')]);
    await _open(t, api);
    await t.tap(find.byKey(const Key('action-assign')));
    await t.pumpAndSettle();
    expect(find.text('Текущий мастер'), findsOneWidget);
    expect(find.byKey(const Key('pick-current-name')), findsOneWidget);
    expect(find.byKey(const Key('pick-sp1')), findsNothing);
    expect(find.byKey(const Key('pick-sp2')), findsOneWidget);
  });

  testWidgets('the executor card opens the employee profile', (t) async {
    final o = order(OrderStatus.assigned, sp: 'sp1');
    await t.pumpWidget(MaterialApp(
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) => withEmployeeProfile(child!),
      home: OrderScreen(order: o, api: FakeApi([o])),
    ));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('order-specialist-open')), 120);
    await t.ensureVisible(find.byKey(const Key('order-specialist-open')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('order-specialist-open')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('order-specialist-open')), findsNothing);
    expect(t.takeException(), isNull);
  });
}
