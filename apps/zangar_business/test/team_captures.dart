import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/ui/deactivation_blocked_screen.dart';
import 'package:zangar_business/ui/home_shell.dart';
import 'package:zangar_business/ui/invite_status_screen.dart';
import 'package:zangar_business/ui/employee_reviews_screen.dart';
import 'package:zangar_business/ui/employee_screen.dart';
import 'package:zangar_business/ui/specialist_schedule_screen.dart';
import 'package:zangar_business/ui/employee_activity_screen.dart';
import 'package:zangar_business/ui/team_stats_screen.dart';

import 'support/shot.dart';
import 'order_fixtures.dart' show FakeApi;
import 'capture_fixtures.dart';

void registerTeamCaptures() {
  testWidgets('capture team stats', skip: !shotsEnabled, (t) async {
    final a = captureOrdersApi();
    a.teamStatsData = const TeamStats(
      activeEmployees: 12,
      completedOrders: 86,
      revenueTenge: 2150000,
      ratingAvg: 4.8,
      dailyCompleted: [12, 14, 11, 16, 15, 8, 6],
      employees: [
        TeamEmployeeStats(id: 'sp1', completed: 28, published: 20, rating: 4.9),
        TeamEmployeeStats(id: 'sp2', completed: 24, published: 18, rating: 4.8),
      ],
      busy: 11,
      free: 1,
      inactive: 1,
    );
    await captureScreen(t, 'team_stats', TeamStatsScreen(api: a, now: DateTime(2026, 12, 16)));
  });

  testWidgets('capture employee', skip: !shotsEnabled, (t) async {
    final a = captureOrdersApi();
    a.days = [for (var weekday = 1; weekday <= 6; weekday++) WorkDay(weekday: weekday, start: '09:00', end: '19:00')];
    a.statsById['sp1'] = const SpecialistStats(
      specialistId: 'sp1',
      completedOrders: 342,
      activeOrders: 2,
      publishedReviews: 126,
      ratingAvg: 4.9,
    );
    final sp = (await a.specialists()).first;
    await captureScreen(t, 'employee', EmployeeScreen(api: a, specialist: sp));
  });

  testWidgets('capture employee activity week', skip: !shotsEnabled, (t) async {
    Order busy(String id, String title, String street, int hour, int duration) => Order(
      id: id,
      status: OrderStatus.assigned,
      serviceTitle: title,
      slot: DateTime(2026, 12, 16, hour),
      slotMinutes: duration,
      street: street,
      apartment: '',
      version: 2,
      specialistId: 'sp1',
      specialistName: 'Ерлан',
      serviceId: 'svc1',
      orderNumber: 'Z-100001',
    );
    const sp0 = Specialist(id: 'sp1', name: 'Ерлан Ахметов', linked: true, active: true, specialtyRu: 'Сантехник', experienceYears: 5);
    final a = FakeApi([], team: const [sp0]);
    a.orders.addAll([
      busy('a1', 'Установка смесителя', 'ул. Абая, 123, кв. 45', 9, 120),
      busy('a2', 'Ремонт унитаза', 'ул. Сатпаева, 56', 12, 120),
      busy('a3', 'Замена труб', 'пр. Достык, 78, кв. 12', 15, 150),
    ]);
    a.days = [for (var weekday = 1; weekday <= 6; weekday++) WorkDay(weekday: weekday, start: '09:00', end: '19:00')];
    // Pushed like in the app, so the header carries its back arrow.
    await captureScreen(
      t,
      'activity_week',
      const SizedBox.shrink(),
      settle: (t) async {
        t.state<NavigatorState>(find.byType(Navigator)).push(
          PageRouteBuilder<void>(pageBuilder: (_, _, _) => EmployeeActivityScreen(api: a, specialist: sp0, initialMonth: DateTime(2026, 12, 16))),
        );
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture specialist schedule', skip: !shotsEnabled, (t) async {
    final a = captureOrdersApi();
    a.specialistScheduleData['sp1'] = [
      for (var weekday = 1; weekday <= 5; weekday++) WorkDay(weekday: weekday, start: '09:00', end: '19:00'),
      const WorkDay(weekday: 6, start: '10:00', end: '18:00'),
    ];
    const sp = Specialist(id: 'sp1', name: 'Ерлан Ахметов', linked: true, active: true, specialtyRu: 'Сантехник', experienceYears: 5);
    await captureScreen(t, 'specialist_schedule', SpecialistScheduleScreen(api: a, specialist: sp));
  });

  testWidgets('capture add employee', skip: !shotsEnabled, (t) async {
    await captureScreen(
      t,
      'add_employee',
      HomeShell(api: captureOrdersApi(), services: captureServicesApi(), onSignOut: () {}),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('tab-team')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('add-specialist')));
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture edit employee', skip: !shotsEnabled, (t) async {
    await captureScreen(
      t,
      'edit_employee',
      HomeShell(api: captureOrdersApi(), services: captureServicesApi(), onSignOut: () {}),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('tab-team')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('specialist-sp1')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('employee-edit')));
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture employee reviews', skip: !shotsEnabled, (t) async {
    final a = captureOrdersApi();
    a.orders.add(
      Order(
        id: 'o9',
        status: OrderStatus.completed,
        serviceTitle: 'Замена смесителя',
        slot: DateTime(2026, 12, 16, 14),
        slotMinutes: 120,
        street: 'ул. Абая, 150',
        apartment: '32',
        version: 2,
        specialistId: 'sp1',
        serviceId: 's1',
      ),
    );
    a.feedbackById['o9'] = OrderFeedback(
      review: OrderReview(
        rating: 5,
        comment: 'Быстро приехал, качественно установил смеситель. Всё аккуратно, спасибо!',
        createdAt: DateTime(2026, 12, 18, 12),
      ),
    );
    final sp = (await a.specialists()).first;
    await captureScreen(t, 'employee_reviews', EmployeeReviewsScreen(api: a, specialist: sp));
  });

  testWidgets('capture deactivate sheet', skip: !shotsEnabled, (t) async {
    await captureScreen(
      t,
      'deactivate_sheet',
      HomeShell(api: captureOrdersApi(), services: captureServicesApi(), onSignOut: () {}),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('tab-profile')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('open-services')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('service-s1')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('svc-details-toggle')));
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture employee orders', skip: !shotsEnabled, (t) async {
    final a = captureOrdersApi();
    final sp = (await a.specialists()).first;
    await captureScreen(
      t,
      'employee_orders',
      EmployeeScreen(api: a, specialist: sp),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('employee-stats-open')));
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture invite', skip: !shotsEnabled, (t) async {
    await captureScreen(
      t,
      'invite',
      HomeShell(api: captureOrdersApi(), services: captureServicesApi(), onSignOut: () {}),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('tab-team')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('add-specialist')));
        await t.pumpAndSettle();
        await t.ensureVisible(find.byKey(const Key('specialist-invite-toggle')));
        await t.tap(find.byKey(const Key('specialist-invite-toggle')));
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture pro link', skip: !shotsEnabled, (t) async {
    final a = captureOrdersApi();
    final sp = (await a.specialists()).first;
    await captureScreen(
      t,
      'pro_link',
      EmployeeScreen(api: a, specialist: sp),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.ensureVisible(find.byKey(const Key('employee-pro-card')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('employee-pro-card')));
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture team list', skip: !shotsEnabled, (t) async {
    final a = captureOrdersApi();
    await captureScreen(
      t,
      'team_list',
      HomeShell(api: a, services: captureServicesApi(), onSignOut: () {}),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('tab-team')));
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture deactivation blocked', skip: !shotsEnabled, (t) async {
    final a = captureOrdersApi();
    a.orders.add(
      Order(
        id: 'live1',
        status: OrderStatus.assigned,
        serviceTitle: 'Замена смесителя',
        slot: DateTime(2026, 12, 16, 14),
        slotMinutes: 60,
        street: 'ул. Абая, 150',
        apartment: '32',
        version: 2,
        specialistId: 'sp1',
      ),
    );
    final sp = (await a.specialists()).first;
    await captureScreen(t, 'deactivation_blocked', DeactivationBlockedScreen(api: a, specialist: sp));
  });

  testWidgets('capture invite status', skip: !shotsEnabled, (t) async {
    const sp = Specialist(id: 'sp9', name: 'Данияр Омаров', active: true, linked: false, phone: '+77010000000', specialtyRu: 'Электрик', inviteStatus: 'expired');
    await captureScreen(t, 'invite_status', InviteStatusScreen(api: captureOrdersApi(), specialist: sp));
  });

  testWidgets('capture employee toggle', skip: !shotsEnabled, (t) async {
    final a = captureOrdersApi();
    final sp = (await a.specialists()).first;
    await captureScreen(
      t,
      'employee_toggle',
      EmployeeScreen(api: a, specialist: sp),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('employee-toggle')));
        await t.pumpAndSettle();
      },
    );
  });
}
