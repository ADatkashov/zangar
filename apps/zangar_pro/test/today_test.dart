import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/ui/dashboard_screen.dart';
import 'package:zangar_pro/ui/dashboard_summary.dart';
import 'package:zangar_pro/ui/job_decline_screen.dart';

import 'support/job_steps.dart';
import 'support/fake_jobs.dart';
import 'workspace_test.dart' show pumpScreen;

final _now = CityTime.now();
DateTime _today(int hour) => DateTime(_now.year, _now.month, _now.day, hour);

Future<void> _show(WidgetTester t, FakeApi api) => pumpScreen(t, api, Scaffold(body: DashboardScreen(api: api)));

void main() {
  group('what the screen is about', () {
    TodayFocus focus(List<Job> jobs) => TodayFocus.from(DashboardDay.from(jobs, _now), _now);

    test('the job under way wins over a new assignment', () {
      final f = focus([
        job(JobStatus.assigned, id: 'new', slot: _today(9)),
        job(JobStatus.accepted, id: 'soon', slot: _today(10)),
        job(JobStatus.enRoute, id: 'way', slot: _today(15)),
      ]);
      expect(f.current?.id, 'way');
      expect(f.fresh, isNull);
      expect(f.later.map((j) => j.id), ['new', 'soon']);
    });

    test('a new assignment comes before an accepted job', () {
      final f = focus([
        job(JobStatus.accepted, id: 'soon', slot: _today(10)),
        job(JobStatus.assigned, id: 'new', slot: _today(15)),
      ]);
      expect(f.current, isNull);
      expect(f.fresh?.id, 'new');
    });

    test('an accepted job of a later day has no action yet', () {
      final f = focus([job(JobStatus.accepted, id: 'later', slot: _today(10).add(const Duration(days: 2)))]);
      expect(f.current, isNull);
      expect(f.later.single.id, 'later');
    });

    test('an assignment for a later day does not hide the job of today', () {
      final f = focus([
        job(JobStatus.accepted, id: 'old', slot: _today(10).subtract(const Duration(days: 1))),
        job(JobStatus.accepted, id: 'today', slot: _today(10)),
        job(JobStatus.assigned, id: 'week', slot: _today(10).add(const Duration(days: 7))),
      ]);
      expect(f.current?.id, 'today');
      expect(f.fresh, isNull);
      expect(f.later.first.id, 'week');
    });

    test('a leftover of an earlier day does not push a new assignment aside', () {
      final f = focus([
        job(JobStatus.accepted, id: 'old', slot: _today(10).subtract(const Duration(days: 1))),
        job(JobStatus.assigned, id: 'next', slot: _today(10).add(const Duration(days: 1))),
      ]);
      expect(f.fresh?.id, 'next');
      expect(f.current, isNull);
    });
  });

  testWidgets('off the line a waiting assignment stays listed', (t) async {
    final api = FakeApi([job(JobStatus.assigned, id: 'n', slot: _today(14))]);
    await _show(t, api);
    await t.tap(find.byKey(const Key('availability-switch')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('today-accept')), findsNothing);
    expect(find.byKey(const Key('next-job-card')), findsOneWidget);
  });

  testWidgets('in work the day figures come before the next order', (t) async {
    final api = FakeApi([
      job(JobStatus.inProgress, id: 'a', slot: _today(10)),
      job(JobStatus.accepted, id: 'b', slot: _today(17)),
    ]);
    await _show(t, api);
    final figures = find.byKey(const Key('summary-view-all'), skipOffstage: false);
    final next = find.byKey(const Key('next-job-card'), skipOffstage: false);
    expect(t.getTopLeft(figures).dy, lessThan(t.getTopLeft(next).dy));
  });

  testWidgets('sliding to the end sends the next step once', (t) async {
    final api = FakeApi([job(JobStatus.accepted, id: 'a', slot: _today(10))]);
    await _show(t, api);
    await t.drag(find.byKey(const Key('slide-thumb')), const Offset(600, 0));
    await t.pumpAndSettle();
    expect(api.calls.where((c) => c.contains('depart')), hasLength(1));
  });

  testWidgets('a short drag sends nothing', (t) async {
    final api = FakeApi([job(JobStatus.accepted, id: 'a', slot: _today(10))]);
    await _show(t, api);
    await t.drag(find.byKey(const Key('slide-thumb')), const Offset(80, 0));
    await t.pumpAndSettle();
    expect(api.calls.where((c) => c.contains('depart')), isEmpty);
  });

  testWidgets('the tap alternative asks first', (t) async {
    final api = FakeApi([job(JobStatus.arrived, id: 'a', slot: _today(10))]);
    await _show(t, api);
    await t.tap(find.byKey(const Key('slide-alternative')));
    await t.pumpAndSettle();
    expect(api.calls.where((c) => c.contains('start')), isEmpty);
    await t.tap(slideConfirm());
    await t.pumpAndSettle();
    expect(api.calls.where((c) => c.contains('start')), hasLength(1));
  });

  testWidgets('a new assignment is accepted from the screen or declined through the reason screen', (t) async {
    final api = FakeApi([job(JobStatus.assigned, id: 'n', slot: _today(14))]);
    await _show(t, api);
    await t.tap(find.byKey(const Key('today-decline')));
    await t.pumpAndSettle();
    expect(find.byType(JobDeclineScreen), findsOneWidget);
    t.state<NavigatorState>(find.byType(Navigator)).pop();
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('today-accept')));
    await t.pumpAndSettle();
    expect(api.calls.where((c) => c.contains('accept')), hasLength(1));
  });

  testWidgets('a step the server refuses is reported and the server state is shown', (t) async {
    final api = FakeApi([job(JobStatus.accepted, id: 'a', slot: _today(10))])..stale = true;
    await _show(t, api);
    await t.drag(find.byKey(const Key('slide-thumb')), const Offset(600, 0));
    await t.pumpAndSettle();
    expect(find.text('Статус заказа уже изменился. Мы обновили данные.'), findsOneWidget);
    expect(find.byKey(const Key('slide-action')), findsNothing);
  });

  testWidgets('no orders: the empty state, no action', (t) async {
    await _show(t, FakeApi([]));
    expect(find.byKey(const Key('today-empty')), findsOneWidget);
    expect(find.byKey(const Key('slide-action')), findsNothing);
    expect(find.byKey(const Key('today-accept')), findsNothing);
  });
}
