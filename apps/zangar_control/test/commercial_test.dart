import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/orders/orders_api.dart';
import 'package:zangar_control/ui/commercial.dart';
import 'package:zangar_design/zangar_design.dart';

import 'support/shot.dart';

void main() {
  final api = HttpControlOrdersApi(
    baseUrl: 'https://example.test',
    send: (build) async {
      final uri = build().url;
      if (uri.path.endsWith('/rules')) return http.Response('[]', 200);
      expect(uri.path, '/api/v1/control/payments/report');
      expect(uri.queryParameters.keys, containsAll(['from', 'to']));
      return http.Response(
        '{"orders":[],"gmvTenge":0,"commissionTenge":0,"payableTenge":0,"refundsTenge":0,"discrepancies":0}',
        200,
      );
    },
  );
  testWidgets('commercial report keeps unconfirmed transfers unknown', (
    t,
  ) async {
    await t.pumpWidget(
      MaterialApp(
        theme: zangarLightTheme(),
        home: CommercialPage(api: api),
      ),
    );
    await t.pumpAndSettle();
    expect(find.textContaining('Transferred ₸\n—'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('commercial capture ${mode.name}', skip: !shotsEnabled, (
      t,
    ) async {
      await captureScreen(
        t,
        'commercial-${mode.name}',
        CommercialPage(api: api),
        mode: mode,
      );
    });
  }
}
