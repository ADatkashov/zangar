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
        '{"orders":[{"provider":"mock","orderNumber":"Z-1","partnerName":"Test","status":"partially_refunded","amountTenge":15000,"commissionTenge":700,"payableTenge":9300,"discrepancyTenge":0,"outstandingTenge":0,"debtTenge":4650,"transferredTenge":13950}],"gmvTenge":15000,"commissionTenge":700,"payableTenge":9300,"debtTenge":4650,"outstandingTenge":0,"refundsTenge":5000,"discrepancies":0}',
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
    expect(find.textContaining('Debt ₸\n4650'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
  testWidgets('the rate confirmation names each field in words', (t) async {
    t.view.physicalSize = const Size(1200, 4000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(theme: zangarLightTheme(), home: CommercialPage(api: api)));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const ValueKey('bps')), '250');
    await t.enterText(find.byKey(const ValueKey('start')), '2027-01-01T00:00:00Z');
    await t.enterText(find.byKey(const ValueKey('reason')), 'New year');
    await t.ensureVisible(find.text('Save rate'));
    await t.tap(find.text('Save rate'));
    await t.pumpAndSettle();
    expect(find.textContaining('Rate: 250 bps (2.50%)'), findsOneWidget);
    expect(find.textContaining('Reason: New year'), findsOneWidget);
    expect(find.textContaining('startsAt'), findsNothing);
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
