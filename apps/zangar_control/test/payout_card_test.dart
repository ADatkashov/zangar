import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/finance/finance_api.dart';
import 'package:zangar_control/ui/ops/payout_card.dart';
import 'package:zangar_design/zangar_design.dart';

import 'ops_screens_test.dart' show FakeFinance;

const FinancePayout _partner = (
  partnerId: 'c1',
  partnerName: 'Чисто Дом',
  payableTenge: 3000,
  clawbackTenge: 0,
  netTenge: 3000,
  legs: 3,
  lastAt: null,
);

/// Serves [total] ledger entries, one per request.
class _Paged extends FakeFinance {
  final offsets = <int>[];
  int total = 2;
  Object? failure;

  @override
  Future<FinancePayoutDetail> payout(String partnerId, {DateTime? from, DateTime? to, int limit = 20, int offset = 0}) async {
    offsets.add(offset);
    if (failure case final e?) throw e;
    return (
      partner: _partner,
      legsTotal: total,
      legs: [
        if (offset < total)
          (
            id: 'l$offset',
            orderNumber: 'Z-$offset',
            kind: 'partner_payable',
            amountTenge: 1000,
            createdAt: DateTime(2026, 12, 12),
          ),
      ],
    );
  }
}

Future<void> _pump(WidgetTester t, FinanceApi api) async {
  await t.pumpWidget(
    MaterialApp(
      theme: zangarLightTheme(),
      supportedLocales: const [Locale('ru')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(body: PayoutCard(api: api, partner: _partner, dialog: true)),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  testWidgets('further entries are read from the server on demand', (t) async {
    final api = _Paged();
    await _pump(t, api);
    expect(find.byKey(const Key('leg-l0')), findsOneWidget);
    expect(find.byKey(const Key('leg-l1')), findsNothing);
    await t.tap(find.byKey(const Key('payout-more')));
    await t.pumpAndSettle();
    expect(api.offsets, [0, 1]);
    expect(find.byKey(const Key('leg-l1')), findsOneWidget);
    expect(find.byKey(const Key('payout-more')), findsNothing);
  });

  testWidgets('a failed read says so and can be repeated', (t) async {
    final api = _Paged()..failure = Exception('down');
    await _pump(t, api);
    expect(find.byKey(const Key('payout-error')), findsOneWidget);
    api.failure = null;
    await t.tap(find.byKey(const Key('payout-retry')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('payout-error')), findsNothing);
    expect(find.byKey(const Key('leg-l0')), findsOneWidget);
  });
}
