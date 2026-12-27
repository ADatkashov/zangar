import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/orders/orders_api.dart';
import 'package:zangar_business/ui/finance.dart';
import 'package:zangar_design/zangar_design.dart';

import 'support/shot.dart';

void main() {
  final api = HttpOrdersApi(
    baseUrl: 'https://example.test',
    send: (build) async {
      final u = build().url;
      expect(u.path, '/api/v1/partner/finance/report');
      expect(u.queryParameters.keys, unorderedEquals(['from', 'to']));
      return http.Response(
        '{"currentTerms":[{"title":"Installation","city":"almaty","bps":0}],"gmvTenge":15000,"refundsTenge":0,"commissionTenge":1050,"payableTenge":13950,"orders":[{"provider":"mock","orderNumber":"Z-1","amountTenge":15000,"bps":700,"commissionTenge":1050,"payableTenge":13950,"adjustmentTenge":0,"refundedTenge":0,"capturedAt":"2026-12-01T00:00:00Z"}]}',
        200,
      );
    },
  );
  testWidgets('separates transfer from accrual', (t) async {
    await t.pumpWidget(
      MaterialApp(
        theme: zangarLightTheme(),
        home: CompanyFinance(api: api),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Transfers unconfirmed'), findsOneWidget);
    await t.tap(find.textContaining('Z-1'));
    await t.pumpAndSettle();
    expect(find.textContaining('7%'), findsOneWidget);
    await t.tap(find.text('Current terms'));
    await t.pumpAndSettle();
    expect(find.text('0%'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('partner report ${mode.name}', skip: !shotsEnabled, (t) async {
      await captureScreen(
        t,
        'partner-${mode.name}',
        CompanyFinance(api: api),
        mode: mode,
        settle: (t) async {
          await t.pumpAndSettle();
          await t.tap(find.textContaining('Z-1'));
          await t.pumpAndSettle();
        },
      );
    });
  }
}
