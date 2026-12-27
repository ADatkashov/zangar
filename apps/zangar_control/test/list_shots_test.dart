
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/ui/finance_screen.dart';
import 'package:zangar_control/ui/queue_screen.dart';

import 'ops_screens_test.dart' show FakeCases, FakeFinance;
import 'support/shot.dart';
import 'ui_test.dart' show FakeApi;
import 'orders_test.dart' show FakeOrders;

/// Server-paged finance and disputes lists (refs 096, 181): the path the real backend drives. Width is the reference
/// canvas minus the shell sidebar. Opt-in like the other captures.
void main() {
  const content = Size(1432, 870);
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('capture finance list ${mode.name}', skip: !shotsEnabled, (t) async {
      await captureScreen(t, 'ctrl-fin-list-${mode.name}', FinanceScreen(api: FakeOrders(), finance: FakeFinance()..count = 8),
          logical: content, mode: mode);
    });
    testWidgets('capture disputes list ${mode.name}', skip: !shotsEnabled, (t) async {
      await captureScreen(t, 'ctrl-dsp-list-${mode.name}', QueueScreen(api: FakeApi(const []), cases: FakeCases()), logical: content, mode: mode);
    });
  }
  Future<void> Function(WidgetTester) tap(List<String> keys) => (t) async {
    await t.pumpAndSettle();
    for (final k in keys) {
      await t.tap(find.byKey(Key(k)).first);
      await t.pumpAndSettle();
    }
  };
  for (final (name, keys) in [('fin-refunds', ['fin-tab-refunds']), ('fin-payouts', ['fin-tab-payouts']), ('fin-payment', ['payment-p1'])]) {
    testWidgets('capture $name', skip: !shotsEnabled, (t) async {
      await captureScreen(t, 'ctrl-$name', FinanceScreen(api: FakeOrders(), finance: FakeFinance()..count = 3), logical: content, settle: tap(keys));
    });
  }
  testWidgets('capture dispute-card', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ctrl-dsp-card', QueueScreen(api: FakeApi(const []), cases: FakeCases()), logical: content, settle: tap(['dispute-d1']));
  });
}
