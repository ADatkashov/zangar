import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/orders/orders_api.dart';
import 'package:zangar_control/shell/monitoring.dart';
import 'package:zangar_design/zangar_design.dart';

void main() {
  testWidgets('SLO rows show the error budget and stay unknown without data', (t) async {
    t.view.physicalSize = const Size(800, 6000);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final api = HttpControlOrdersApi(
      baseUrl: 'https://hs.test',
      send: (build) async => http.Response(
        jsonEncode({
          'configured': true,
          'values': {'avail_home': 99.95, 'budget_home': 50.4, 'avail_beauty': 99.5, 'budget_beauty': -400.0},
        }),
        200,
      ),
    );
    await t.pumpWidget(MaterialApp(theme: zangarLightTheme(), home: MonitoringScreen(api: api)));
    await t.pumpAndSettle();
    expect(find.textContaining('99.950% · '), findsOneWidget);
    expect(find.textContaining('50%'), findsOneWidget);
    expect(find.textContaining('99.500% · '), findsOneWidget);
    expect(find.textContaining('-400'), findsNothing);
    expect(find.text('Platform Core'), findsOneWidget);
  });
}
