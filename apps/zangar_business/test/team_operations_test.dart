import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/ui/team_stats_screen.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/ui/employee_activity_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'order_fixtures.dart' show FakeApi, aida, erlan, pump;
import 'support/order_fixture.dart';

void main() {
  testWidgets('employee profile shows server statistics; a failure offers a retry', (t) async {
    final api = FakeApi([namedOrder(OrderStatus.completed, 'done1', 'Электрик')])
      ..statsData = const SpecialistStats(
        specialistId: 'sp1',
        completedOrders: 12,
        activeOrders: 2,
        publishedReviews: 9,
        ratingAvg: 4.8,
      );
    await pump(t, api, size: const Size(400, 1400));
    await t.tap(find.byKey(const Key('tab-team')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('specialist-sp1')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('employee-stats')));
    await t.pumpAndSettle();
    expect(find.text('12'), findsOneWidget);
    expect(find.text('4,8'), findsOneWidget);
    expect(find.byKey(const Key('employee-stat-completed')), findsOneWidget);
    expect(find.byKey(const Key('employee-stat-rating')), findsOneWidget);
    expect(api.calls, contains('specialistStats:sp1'));

    final failing = FakeApi([])..statsError = const OrdersApiException(502, 'http_502');
    await pump(t, failing, size: const Size(400, 1400));
    await t.tap(find.byKey(const Key('tab-team')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('specialist-sp1')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('employee-stats')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('employee-stats-failed')), findsOneWidget);
    failing.statsError = null;
    await t.tap(find.byKey(const Key('employee-stats-retry')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('employee-stats')), findsOneWidget);
  });

  testWidgets('team statistics: server aggregates, chart, employee rows sorted by completed orders', (t) async {
    final api = FakeApi([], team: [erlan, aida]);
    api.teamStatsData = const TeamStats(
      activeEmployees: 2,
      completedOrders: 12,
      revenueTenge: 150000,
      ratingAvg: 4.5,
      dailyCompleted: [1, 0, 3, 2, 4, 1, 1],
      employees: [
        TeamEmployeeStats(id: 'sp1', completed: 3, published: 2, rating: 4.5),
        TeamEmployeeStats(id: 'sp2', completed: 9, published: 7, rating: 5),
      ],
      busy: 1,
      free: 1,
      inactive: 0,
    );
    await pump(t, api, size: const Size(400, 1400));
    await t.tap(find.byKey(const Key('tab-team')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('team-menu')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('open-team-stats')));
    await t.pumpAndSettle();
    expect(find.text('Статистика команды'), findsOneWidget);
    expect(api.calls, contains('teamStats'));
    expect(find.byKey(const Key('ts-chart')), findsOneWidget);
    expect(find.byKey(const Key('ts-orders')), findsOneWidget);
    expect(find.byKey(const Key('ts-period-custom')), findsNothing);
    expect(find.byKey(const Key('team-stat-sp1')), findsOneWidget);
    expect(find.byKey(const Key('team-stat-sp2')), findsOneWidget);
    // sp2 (9 completed) sorts above sp1 (3 completed)
    expect(
      t.getTopLeft(find.byKey(const Key('team-stat-sp2'))).dy,
      lessThan(t.getTopLeft(find.byKey(const Key('team-stat-sp1'))).dy),
    );
    // no orders in the fake list: nobody is on a job
    expect(find.text('0 заказов · свободен'), findsNWidgets(2));
    // switching the period reloads with the new range
    await t.tap(find.byKey(const Key('ts-period-month')));
    await t.pumpAndSettle();
    expect(api.lastTeamStatsRange!.duration.inDays, 29);
  });

  testWidgets('team statistics count the period orders and mark who is on a job', (t) async {
    final api = FakeApi([namedOrder(OrderStatus.inProgress, 'a1', 'Электрик', specialistId: 'sp1'), namedOrder(OrderStatus.cancelled, 'a2', 'Уборка', specialistId: 'sp1')], team: [erlan, aida])
      ..teamStatsData = const TeamStats(
        activeEmployees: 2,
        completedOrders: 0,
        revenueTenge: 0,
        dailyCompleted: [0],
        employees: [TeamEmployeeStats(id: 'sp1', completed: 0, published: 0), TeamEmployeeStats(id: 'sp2', completed: 0, published: 0)],
        busy: 1,
        free: 1,
        inactive: 0,
      );
    t.view.physicalSize = const Size(400, 1400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: TeamStatsScreen(api: api, now: DateTime(2026, 12, 8))));
    await t.pumpAndSettle();
    expect(find.descendant(of: find.byKey(const Key('ts-orders')), matching: find.text('1')), findsOneWidget);
    expect(find.text('1 order · busy'), findsOneWidget);
    expect(find.text('0 orders · free'), findsOneWidget);
  });

  testWidgets('team statistics without money show a dash', (t) async {
    final api = FakeApi([], team: [erlan, aida])
      ..teamStatsData = const TeamStats(activeEmployees: 2, completedOrders: 12, revenueTenge: null, dailyCompleted: [1, 2], employees: [], busy: 0, free: 2, inactive: 0);
    await pump(t, api, size: const Size(400, 1400));
    await t.tap(find.byKey(const Key('tab-team')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('team-menu')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('open-team-stats')));
    await t.pumpAndSettle();
    expect(find.descendant(of: find.byKey(const Key('ts-revenue')), matching: find.text('—')), findsOneWidget);
  });

  testWidgets('employee activity calendar counts orders per day and opens the day list', (t) async {
    final api = FakeApi([
      namedOrder(OrderStatus.confirmed, 'a1', 'Электрик', specialistId: 'sp1', number: 'Z-200001'),
      Order(
        id: 'a2',
        status: OrderStatus.completed,
        serviceTitle: 'Сантехник',
        slot: DateTime(2026, 12, 8, 12),
        street: 'Абая 10',
        apartment: '25',
        version: 1,
        specialistId: 'sp1',
        specialistName: 'Ерлан',
        serviceId: 'svc1',
        orderNumber: 'Z-200002',
      ),
      namedOrder(OrderStatus.pending, 'other', 'Уборка', specialistId: 'sp2'),
    ]);
    // namedOrder slots are 2026-12-08 10:00 for a1; a2 is the same day 12:00.
    await pump(t, api, size: const Size(400, 1400));
    await t.tap(find.byKey(const Key('tab-team')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('specialist-sp1')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('employee-activity')));
    await t.tap(find.byKey(const Key('employee-activity')));
    await t.pumpAndSettle();
    expect(find.text('Занятость'), findsOneWidget);
    await t.tap(find.byWidgetPredicate((w) => w is BackButton || w.key == const Key('biz-back')));
    await t.pumpAndSettle();
    // Deterministic month: pump the calendar directly in December 2026 (the button flow
    // above starts at the current month, which depends on the runner's clock).
    await t.pumpWidget(
      MaterialApp(
        theme: zangarLightTheme(),
        supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: EmployeeActivityScreen(
          api: api,
          specialist: const Specialist(id: 'sp1', name: 'Ерлан', linked: true, active: true),
          initialMonth: DateTime(2026, 12),
        ),
      ),
    );
    await t.pumpAndSettle();
    // W4: week is the default mode; the month grid keeps its keys in month mode.
    await t.tap(find.byKey(const Key('activity-mode-month')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('activity-day-2026-12-08')), findsOneWidget);
    await t.tap(find.byKey(const Key('activity-day-2026-12-08')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('activity-order-a1')), findsOneWidget);
    expect(find.byKey(const Key('activity-order-a2')), findsOneWidget);
    await t.tap(find.byKey(const Key('activity-day-2026-12-09')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('activity-empty-day')), findsOneWidget);
    // month navigation moves the grid away from December
    await t.tap(find.byKey(const Key('activity-prev-month')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('activity-day-2026-11-30')), findsOneWidget);
    expect(find.byKey(const Key('activity-day-2026-12-08')), findsNothing);
  });

  testWidgets('employee activity week: only what BZ-V3-081 draws, with times from the server duration snapshot', (t) async {
    Order busy(String id, int hour, int duration) => Order(
      id: id,
      status: OrderStatus.assigned,
      serviceTitle: 'Замена смесителя',
      slot: DateTime(2026, 12, 8, hour),
      slotMinutes: duration,
      street: 'ул. Абая, 123',
      apartment: '45',
      version: 2,
      specialistId: 'sp1',
      specialistName: 'Ерлан',
      serviceId: 'svc1',
      orderNumber: 'Z-300010',
    );
    final api = FakeApi([
      busy('w1', 9, 120),
      busy('w2', 12, 120),
      Order(id: 'gone', status: OrderStatus.cancelled, serviceTitle: 'Отменённый', slot: DateTime(2026, 12, 8, 15), street: '', apartment: '', version: 1, specialistId: 'sp1'),
    ]);
    api.days = [for (var weekday = 1; weekday <= 6; weekday++) WorkDay(weekday: weekday, start: '09:00', end: '19:00')];
    await pump(t, api, size: const Size(400, 1600));
    await t.pumpWidget(
      MaterialApp(
        theme: zangarLightTheme(),
        supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: EmployeeActivityScreen(
          api: api,
          specialist: const Specialist(id: 'sp1', name: 'Ерлан', linked: true, active: true, specialtyRu: 'Сантехник'),
          initialMonth: DateTime(2026, 12, 8),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const Key('activity-week-day-2026-12-08')), findsOneWidget);
    expect(find.byKey(const Key('activity-mode-week')), findsOneWidget);
    // the strip opens with the day before the selected one and reaches other weeks by scrolling
    expect(
      t.getTopLeft(find.byKey(const Key('activity-week-day-2026-12-07'))).dx,
      closeTo(t.getTopLeft(find.byKey(const Key('activity-day-strip'))).dx, 1),
    );
    Finder inOrder(String id, String text) => find.descendant(of: find.byKey(Key('activity-order-$id')), matching: find.text(text));
    expect(inOrder('w1', '09:00–11:00'), findsOneWidget);
    expect(inOrder('w2', '12:00–14:00'), findsOneWidget);
    // a cancelled request does not occupy the specialist
    expect(find.byKey(const Key('activity-order-gone')), findsNothing);
    // not drawn by the frame: menu, week navigator, day heading, free gaps, stat cards, schedule footer
    for (final key in const [
      'activity-menu',
      'activity-prev-week',
      'activity-next-week',
      'activity-week-label',
      'activity-timeline-title',
      'activity-summary-orders',
      'activity-summary-free',
      'activity-summary-load',
      'activity-schedule-card',
    ]) {
      expect(find.byKey(Key(key)), findsNothing, reason: key);
    }
    expect(find.textContaining('Свободно'), findsNothing);
    await t.drag(find.byKey(const Key('activity-day-strip')), const Offset(-448, 0));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('activity-week-day-2026-12-15')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('activity-empty-day')), findsOneWidget);
    // an order without a duration snapshot shows its start only
    final bare = FakeApi([
      Order(
        id: 'b1',
        status: OrderStatus.assigned,
        serviceTitle: 'Диагностика',
        slot: DateTime(2026, 12, 8, 10),
        street: 'ул. Достык, 5',
        apartment: '3',
        version: 2,
        specialistId: 'sp1',
      ),
    ]);
    await t.pumpWidget(
      MaterialApp(
        theme: zangarLightTheme(),
        supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: EmployeeActivityScreen(
          key: const Key('bare-activity'),
          api: bare,
          specialist: const Specialist(id: 'sp1', name: 'Ерлан', linked: true, active: true),
          initialMonth: DateTime(2026, 12, 8),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.descendant(of: find.byKey(const Key('activity-order-b1')), matching: find.text('10:00')), findsOneWidget);
  });

  testWidgets('invite form sends a phone invite and the team shows the pending badge', (t) async {
    final api = FakeApi([]);
    await pump(t, api, openQueue: false, size: const Size(400, 1000));
    await t.tap(find.byKey(const Key('tab-team')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('team-menu')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('team-invite')));
    await t.pumpAndSettle();
    expect(find.text('Пригласить сотрудника'), findsOneWidget);
    await t.enterText(find.byKey(const Key('specialist-name')), 'Новый Мастер');
    // phone is required for an invite
    await t.scrollUntilVisible(find.byKey(const Key('specialist-save')), 120, scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('specialist-save')));
    await t.pumpAndSettle();
    expect(find.text('Укажите номер телефона'), findsOneWidget);
    await t.enterText(find.byKey(const Key('specialist-phone')), '+77010000099');
    await t.scrollUntilVisible(find.byKey(const Key('specialist-save')), 120, scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('specialist-save')));
    await t.pumpAndSettle();
    expect(api.calls, contains('inviteSpecialist:+77010000099'));
    expect(find.text('Приглашение отправлено'), findsOneWidget);
    // the employee profile offers a resend while the invite is pending
    await t.tap(find.text('Новый Мастер'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('employee-invite-row')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('employee-invite-row')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('employee-invite-status')), findsOneWidget);
    await t.tap(find.byKey(const Key('employee-invite-resend')));
    await t.pumpAndSettle();
    expect(api.calls, contains('resendInvite:sp-inv-3'));
  });

  testWidgets('specialist schedule screen saves personal hours; picker marks outside-hours specialists', (t) async {
    final api = FakeApi([namedOrder(OrderStatus.confirmed, 'c1', 'Электрик')]); // slot 2026-12-08 10:00 (Tuesday)
    // 2026-12-08 is a Tuesday: sp1 works Mondays only, sp2 has no personal restriction.
    api.specialistScheduleData['sp1'] = [WorkDay(weekday: 1, start: '09:00', end: '18:00')];
    await pump(t, api, size: const Size(400, 1400));

    // employee profile -> personal schedule editor
    await t.tap(find.byKey(const Key('tab-team')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('specialist-sp1')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('employee-schedule')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('employee-schedule')));
    await t.pumpAndSettle();
    expect(find.text('График мастера'), findsOneWidget);
    await t.tap(find.byKey(const Key('spec-day-on-2')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('spec-schedule-save')));
    await t.pumpAndSettle();
    expect(api.specialistScheduleSaves['sp1']?.map((d) => d.weekday), [1, 2]);
    expect(find.text('График сохранён.'), findsOneWidget);
    await t.tap(find.byTooltip('Назад'));
    await t.pumpAndSettle();
    await t.tap(
      find.byWidgetPredicate((w) => w is BackButton || w.key == const Key('biz-back')),
    ); // back from the employee profile to the shell tabs
    await t.pumpAndSettle();

    // picker: sp1 is outside his hours for the Tuesday slot and cannot be picked
    // (the save above added Tuesday to the fake's data; restore the Monday-only restriction)
    api.specialistScheduleData['sp1'] = [WorkDay(weekday: 1, start: '09:00', end: '18:00')];
    await t.tap(find.byKey(const Key('tab-queue')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('order-c1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('order-c1')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('action-assign')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('action-assign')));
    await t.pumpAndSettle();
    expect(find.text('Не работает в это время'), findsOneWidget);
    await t.tap(find.byKey(const Key('pick-sp1')));
    await t.pumpAndSettle();
    // The busy sp1 cannot be picked; preselection has moved to the free sp2.
    expect(t.widget<FilledButton>(find.byKey(const Key('pick-confirm'))).onPressed, isNotNull);
    await t.tap(find.byKey(const Key('pick-sp2')));
    await t.pumpAndSettle();
    expect(t.widget<FilledButton>(find.byKey(const Key('pick-confirm'))).onPressed, isNotNull);
  });
}
