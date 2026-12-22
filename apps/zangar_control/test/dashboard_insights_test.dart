import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/orders/orders_api.dart';
import 'package:zangar_control/shell/insights_api.dart';
import 'package:zangar_control/shell/overview_insights.dart';
import 'package:zangar_design/zangar_design.dart';

Widget _host(Future<DashboardInsights?> future) => MaterialApp(
  theme: zangarLightTheme(),
  locale: const Locale('ru'),
  supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: Scaffold(
    body: SingleChildScrollView(child: OverviewInsights(future: future)),
  ),
);

void main() {
  test('money groups thousands with non-breaking spaces', () {
    expect(OverviewInsights.money(42580000), '42\u00a0580\u00a0000\u00a0₸');
    expect(OverviewInsights.money(0), '0\u00a0₸');
  });

  test('client sends the window and parses server aggregates', () async {
    late Uri seen;
    final api = HttpControlOrdersApi(
      baseUrl: 'https://home.invalid',
      send: (build) async {
        seen = build().url;
        return http.Response(
          jsonEncode({
            'from': '2027-01-01T00:00:00+05:00',
            'to': '2027-01-02T00:00:00+05:00',
            'paidOrders': 3,
            'turnoverTenge': 15000,
            'reviews': 2,
            'rating': 4.5,
            'cities': [
              {'city': 'Алматы', 'orders': 5},
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      },
    );
    final data = await api.insights(days: 7, ago: 1);
    expect(seen.path, '/api/v1/control/dashboard/insights');
    expect(seen.queryParameters, {'days': '7', 'ago': '1'});
    expect(data.turnoverTenge, 15000);
    expect(data.rating, 4.5);
    expect(data.cities.single, (city: 'Алматы', orders: 5));
  });

  testWidgets('cards show real turnover, rating and cities', (t) async {
    await t.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      _host(
        Future.value((
          paidOrders: 3,
          turnoverTenge: 15000,
          reviews: 2,
          rating: 4.5,
          cities: [(city: 'Алматы', orders: 5), (city: 'Астана', orders: 2)],
        )),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('15\u00a0000\u00a0₸'), findsOneWidget);
    expect(find.text('4.5'), findsOneWidget);
    expect(find.text('Алматы'), findsOneWidget);
    expect(find.text('Астана'), findsOneWidget);
  });

  testWidgets('absent data is shown honestly, never invented', (t) async {
    await t.binding.setSurfaceSize(const Size(360, 900));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      _host(
        Future.value((
          paidOrders: 0,
          turnoverTenge: 0,
          reviews: 0,
          rating: null,
          cities: <({String city, int orders})>[],
        )),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Нет оценок за период'), findsOneWidget);
    expect(find.text('Нет заказов за период'), findsOneWidget);
    await t.pumpWidget(_host(Future.value(null)));
    await t.pumpAndSettle();
    expect(find.text('Не удалось загрузить'), findsNWidgets(3));
  });
}
