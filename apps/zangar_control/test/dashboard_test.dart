import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/orders/orders_api.dart';
import 'package:zangar_control/shell/overview_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'support_test.dart' show FakeSupport;
import 'ui_test.dart' show FakeApi;

void main() {
  testWidgets(
    'dashboard uses server totals above the list cap and compares disjoint periods',
    (t) async {
      await t.binding.setSurfaceSize(const Size(1440, 1024));
      addTearDown(() => t.binding.setSurfaceSize(null));
      var denied = false;
      final requests = <String>[];
      final orders = HttpControlOrdersApi(
        baseUrl: 'https://home.invalid',
        send: (build) async {
          final path = build().url.path;
          requests.add(path);
          if (denied) return http.Response('{"code":"forbidden"}', 403);
          if (path == '/api/v1/control/booking-requests') {
            return http.Response('[]', 200);
          }
          if (path == '/api/v1/control/dashboard/insights') {
            return http.Response(
              jsonEncode({
                'paidOrders': 1,
                'turnoverTenge': 5000,
                'reviews': 0,
                'rating': null,
                'cities': [],
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'asOf': '2027-01-01T07:00:00+05:00',
              'clients': 1234,
              'partners': 900,
              'needsAttention': 450,
              'buckets': [
                for (final (day, count) in [
                  (0, 600),
                  (1, 300),
                  (6, 2),
                  (7, 100),
                  (29, 10),
                  (30, 500),
                  (59, 20),
                ])
                  {
                    'daysAgo': day,
                    'hour': 0,
                    'status': 'completed',
                    'orders': count,
                  },
              ],
            }),
            200,
          );
        },
      );
      await t.pumpWidget(
        MaterialApp(
          theme: zangarLightTheme(),
          supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Scaffold(
            body: OverviewScreen(
              disputes: FakeApi([]),
              support: FakeSupport(),
              orders: orders,
              onDisputes: () {},
              onSupport: () {},
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      String count() =>
          t.widget<Text>(find.byKey(const Key('dash-orders-count'))).data!;
      expect(count(), '600');
      expect(find.text('100%'), findsWidgets);
      expect(find.text('1234'), findsOneWidget);
      expect(find.text('900'), findsOneWidget);
      expect(find.text('450'), findsOneWidget);
      for (final (period, value, date) in [
        ('yesterday', '300', '31.12.2026'),
        ('week', '902', '26.12.2026 – 01.01.2027'),
        ('month', '1012', '03.12.2026 – 01.01.2027'),
      ]) {
        await t.tap(find.byKey(Key('period-$period')));
        await t.pumpAndSettle();
        expect(count(), value);
        expect(find.text(date), findsOneWidget);
      }
      // Insights are refetched per selected period, so compare the distinct endpoints.
      expect(
        requests.toSet(),
        unorderedEquals([
          '/api/v1/control/booking-requests',
          '/api/v1/control/dashboard',
          '/api/v1/control/dashboard/insights',
        ]),
      );
      denied = true;
      await t.tap(find.byKey(const Key('overview-refresh')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('dashboard-forbidden')), findsOneWidget);
      expect(find.text('1234'), findsNothing);
      expect(t.takeException(), isNull);
    },
  );
}
