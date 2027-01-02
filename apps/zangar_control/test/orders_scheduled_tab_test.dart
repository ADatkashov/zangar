import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/orders/orders_page_api.dart';
import 'package:zangar_control/ui/orders_monitor_head.dart';
import 'package:zangar_control/ui/finance_v31.dart' show V31Surface;
import 'package:zangar_design/zangar_design.dart';

Map<String, dynamic> _summary({int? scheduled}) => {
  for (final k in ['all', 'created', 'assigned', 'inWork', 'completed', 'cancelled', 'problems']) k: 1,
  'completedToday': 0,
  'cancelledToday': 0,
  'scheduled': ?scheduled,
};

Future<List<String>> _tabs(WidgetTester t, {int? scheduled, bool phone = false}) async {
  final picked = <String>[];
  await t.pumpWidget(
    MaterialApp(
      theme: zangarLightTheme(),
      home: Scaffold(
        body: V31Surface(child: OrdersMonitorTabs(
          data: OrderRowsPage(
            page: 0,
            size: 20,
            total: 1,
            problems: 1,
            items: const [],
            summary: OrderSummaryCounts.fromJson(_summary(scheduled: scheduled)),
          ),
          selected: 'all',
          filtered: false,
          phone: phone,
          onSelect: picked.add,
        )),
      ),
    ),
  );
  final tab = find.byKey(const Key('seg-scheduled'));
  if (tab.evaluate().isNotEmpty) await t.tap(tab);
  return picked;
}

void main() {
  testWidgets('the scheduled tab is on the wide frame only, and only when the server counts it', (t) async {
    expect(await _tabs(t, scheduled: 41), ['scheduled']);
    await _tabs(t);
    expect(find.byKey(const Key('seg-scheduled')), findsNothing);
    await _tabs(t, scheduled: 41, phone: true);
    expect(find.byKey(const Key('seg-scheduled')), findsNothing);
  });
}
