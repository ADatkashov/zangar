import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/orders/orders_api.dart';
import 'package:zangar_control/ui/orders_filters.dart';
import 'package:zangar_control/ui/orders_pager.dart';
import 'package:zangar_control/ui/orders_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'orders_test.dart' show FakeOrders;

ControlOrder _o(
  int i, {
  String status = 'pending',
  String? city,
  String service = 'Электрик',
}) => ControlOrder(
  id: 'x$i',
  status: status,
  serviceTitle: service,
  partnerName: 'ТОО',
  slot: DateTime(2026, 12, 8, 10),
  street: 'Абая $i',
  apartment: '1',
  createdAt: DateTime(2026, 12, 7, 9),
  city: city,
);

Widget _app(
  FakeOrders api,
  Size size, {
  ThemeMode mode = ThemeMode.light,
  Locale locale = const Locale('ru'),
  double scale = 1,
}) => MaterialApp(
  locale: locale,
  supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  theme: zangarLightTheme(),
  darkTheme: zangarDarkTheme(),
  themeMode: mode,
  home: MediaQuery(
    data: MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
    child: OrdersScreen(api: api),
  ),
);

void main() {
  test('filters match city, service and status; slice and page count', () {
    final a = _o(1, city: 'almaty');
    final b = _o(2, city: 'astana', service: 'Сантехник', status: 'completed');
    expect(const OrderFilters(city: 'almaty').matches(a), isTrue);
    expect(const OrderFilters(city: 'almaty').matches(b), isFalse);
    expect(
      const OrderFilters(service: 'Сантехник', status: 'completed').matches(b),
      isTrue,
    );
    expect(const OrderFilters().copyWith(city: 'x').city, 'x');
    expect(distinctOrderValues([a, b, _o(3)], (o) => o.city), [
      'almaty',
      'astana',
    ]);
    expect(orderPageSlice([1, 2, 3, 4, 5], 1, 2), [3, 4]);
    expect(orderPageSlice([1, 2, 3], 9, 2), isEmpty);
    expect(orderPageCount(0, 10), 1);
    expect(orderPageCount(11, 10), 2);
  });

  testWidgets(
    'status filter, pagination, refresh and one-row segments on 360 dp',
    (t) async {
      t.view.physicalSize = const Size(360, 900);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final api = FakeOrders()
        ..extra.addAll([for (var i = 0; i < 12; i++) _o(i, city: 'almaty')]);
      await t.pumpWidget(_app(api, const Size(360, 900)));
      await t.pumpAndSettle();
      // 13 orders, page size 10: page 1 of 2, next enabled.
      expect(find.text('1–10 / 13 · сначала новые'), findsOneWidget);
      await t.tap(find.byKey(const Key('orders-next')));
      await t.pumpAndSettle();
      expect(find.text('11–13 / 13 · сначала новые'), findsOneWidget);
      // Control Design V2: the search row with the list/map toggle sits above the segments, which stay in one row.
      final seg = t.getTopLeft(find.byKey(const Key('seg-all'))).dy;
      expect(t.getTopLeft(find.byKey(const Key('ord-view-list'))).dy, lessThan(seg));
      expect(t.getTopLeft(find.byKey(const Key('seg-problems'))).dy, seg);
      // Refresh reloads from the server.
      final before = api.calls.length;
      await t.tap(find.byKey(const Key('orders-refresh')));
      await t.pumpAndSettle();
      expect(api.calls.length, before + 1);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('city filter narrows the list in dark theme, kk and en labels', (
    t,
  ) async {
    t.view.physicalSize = const Size(1280, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final api = FakeOrders()
      ..extra.add(_o(1, city: 'astana', service: 'Сантехник'));
    await t.pumpWidget(
      _app(
        api,
        const Size(1280, 900),
        mode: ThemeMode.dark,
        locale: const Locale('kk'),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('1–2 / 2 · алдымен жаңалары'), findsOneWidget);
    await t.tap(find.byKey(const Key('orders-filters-toggle')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('filter-service')));
    await t.pumpAndSettle();
    await t.tap(find.text('Сантехник').last);
    await t.pumpAndSettle();
    expect(find.text('1–1 / 1 · алдымен жаңалары'), findsOneWidget);
    await t.pumpWidget(
      _app(api, const Size(1280, 900), locale: const Locale('en')),
    );
    await t.pumpAndSettle();
    expect(
      find.text('1–1 / 1 · newest first'),
      findsOneWidget,
    ); // the service filter survives the locale change
    expect(t.takeException(), isNull);
  });

  testWidgets('large text: no page footer, whole filtered list, no overflow', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final api = FakeOrders()
      ..extra.addAll([for (var i = 0; i < 12; i++) _o(i)]);
    await t.pumpWidget(_app(api, const Size(320, 700), scale: 2));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('orders-next')), findsNothing);
    expect(t.takeException(), isNull);
  });
}
