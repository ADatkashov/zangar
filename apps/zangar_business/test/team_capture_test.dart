import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/ui/employee_screen.dart';
import 'package:zangar_business/ui/team_stats_screen.dart';

import 'support/shot.dart';
import 'order_fixtures.dart' show FakeApi, order;

FakeApi referenceTeam() {
  const people = [
    ('Ерлан Ахметов', 'Сантехник', 28, 4.9),
    ('Айдар Нурланов', 'Электрик', 24, 4.8),
    ('Динара Касымова', 'Клининг', 18, 4.8),
  ];
  final now = DateTime.now();
  final api = FakeApi([
    for (final (index, title) in ['Замена смесителя', 'Замена смесителя', 'Установка розетки'].indexed)
      order(OrderStatus.completed, id: 'p$index', title: title, slot: DateTime(now.year, now.month, now.day - 1, 10)),
  ], team: [
    for (final (index, p) in people.indexed)
      Specialist(id: 's$index', name: p.$1, specialtyRu: p.$2, linked: true, active: true),
  ]);
  for (final (index, p) in people.indexed) {
    api.statsById['s$index'] = SpecialistStats(
      specialistId: 's$index', completedOrders: p.$3, activeOrders: 1,
      publishedReviews: 10, ratingAvg: p.$4,
    );
  }
  return api;
}

void main() {
  testWidgets('team statistics reference 52', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ref52', TeamStatsScreen(api: referenceTeam()),
        logical: const Size(400, 800));
  });

  testWidgets('employee actions reference 56', skip: !shotsEnabled, (t) async {
    const active = Specialist(id: 's0', name: 'Ерлан Ахметов', linked: true, active: true, specialtyRu: 'Сантехник');
    await captureScreen(t, 'employee_actions', EmployeeScreen(api: referenceTeam(), specialist: active), settle: (t) async {
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('employee-tab-actions')));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.byKey(const Key('employee-toggle')), 120);
      await t.pumpAndSettle();
    });
  });

  testWidgets('employee deactivate sheet reference 56', skip: !shotsEnabled, (t) async {
    const active = Specialist(id: 's0', name: 'Ерлан Ахметов', linked: true, active: true, specialtyRu: 'Сантехник');
    await captureScreen(t, 'deactivate_employee', EmployeeScreen(api: referenceTeam(), specialist: active), settle: (t) async {
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('employee-tab-actions')));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.byKey(const Key('employee-toggle')), 120);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('employee-toggle')));
      await t.pumpAndSettle();
    });
  });

  testWidgets('employee profile tabs reference 56', skip: !shotsEnabled, (t) async {
    const active = Specialist(id: 's0', name: 'Ерлан Ахметов', linked: true, active: true, specialtyRu: 'Сантехник');
    for (final tab in ['info', 'schedule', 'orders', 'actions']) {
      await captureScreen(t, 'employee_tab_$tab', EmployeeScreen(api: referenceTeam(), specialist: active), settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(Key('employee-tab-$tab')));
        await t.pumpAndSettle();
      });
    }
  });
}
