import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_business/auth/biz_auth.dart';
import 'package:zangar_business/onboarding/onboarding_flow.dart';
import 'package:zangar_business/ui/sign_in_screen.dart';
import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/services/services_api.dart';
import 'package:zangar_business/onboarding/onboarding_api.dart';
import 'package:zangar_business/shell/app_settings.dart';
import 'package:zangar_business/shell/company_edit_screen.dart';
import 'package:zangar_business/shell/company_profile.dart';
import 'package:zangar_business/shell/profile_screen.dart';
import 'package:zangar_business/shell/splash.dart';
import 'package:zangar_business/ui/home_shell.dart';
import 'support/incoming_order_fixture.dart';
import 'package:zangar_business/ui/order_screen.dart';
import 'package:zangar_business/ui/employee_reviews_screen.dart';
import 'package:zangar_business/ui/employee_screen.dart';
import 'package:zangar_business/ui/service_wizard.dart';
import 'package:zangar_business/ui/dispute_detail_screen.dart';
import 'package:zangar_business/ui/disputes_screen.dart';
import 'package:zangar_business/ui/estimate_detail_screen.dart';
import 'package:zangar_business/ui/order_accepted_screen.dart';
import 'package:zangar_business/ui/order_history_screen.dart';
import 'package:zangar_business/ui/service_status_screen.dart';
import 'package:zangar_business/ui/overview_screen.dart';
import 'package:zangar_business/ui/service_categories_screen.dart';
import 'package:zangar_business/ui/services_screen.dart';
import 'package:zangar_business/ui/specialist_schedule_screen.dart';
import 'package:zangar_business/ui/employee_activity_screen.dart';
import 'package:zangar_business/ui/team_stats_screen.dart';
import 'package:zangar_business/ui/today_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'service_fixtures.dart' show FakeServices;
import 'support/shot.dart';
import 'order_fixtures.dart' show FakeApi;

class _CaptureSession implements IdentitySession {
  @override
  Stream<IdentityEvent> get events => const Stream.empty();

  @override
  Future<NativePhoneChallenge> requestPhoneCode(String value) async => NativePhoneChallenge(
        txn: 'capture transaction',
        codeLength: 6,
        resendAfter: const Duration(seconds: 60),
        expiresIn: const Duration(seconds: 120),
        cooldown: false,
        pkce: PkceSession(),
        sentAt: DateTime.now(),
      );

  @override
  Future<void> verifyPhoneCode(NativePhoneChallenge challenge, String value) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

OnboardingApi _onboardingApi(Map<String, Object?> application) => OnboardingApi(
      baseUrl: 'https://onboarding.test',
      send: (build) async {
        final url = build().url.path;
        final body = url.endsWith('/setup')
            ? {
                'cities': [
                  {'slug': 'almaty', 'nameRu': 'Алматы', 'nameKk': 'Алматы', 'nameEn': 'Almaty'},
                ],
                'sectors': [
                  {'slug': 'home-services', 'nameRu': 'Домашние услуги', 'nameKk': 'Тұрмыстық қызметтер', 'nameEn': 'Home services'},
                ],
                'policy': {'version': 'v1', 'termsUrl': 'https://example.com/terms', 'privacyUrl': 'https://example.com/privacy'},
              }
            : application;
        return http.Response.bytes(utf8.encode(jsonEncode(body)), 200);
      },
    );

Map<String, Object?> _applicationFor(OnboardingStep step) => {
      'id': 'fixture',
      'status': switch (step) {
        OnboardingStep.pending => 'UNDER_REVIEW',
        OnboardingStep.rejected => 'REJECTED',
        OnboardingStep.active => 'ACTIVE',
        _ => 'DRAFT',
      },
      if (step.index > OnboardingStep.representative.index)
        'representative': {'firstName': 'Dev', 'lastName': 'Applicant', 'policyVersion': 'v1'},
      if (step.index > OnboardingStep.company.index)
        'company': {
          'legalForm': 'LLP',
          'registrationNumber': '230640123456',
          'officialName': 'ТОО «Мастер Сервис Алматы»',
          'sector': 'home-services',
        },
      if (step.index > OnboardingStep.profile.index)
        'profile': {
          'tradeName': 'Мастер Сервис Алматы',
          'city': 'almaty',
          'address': 'ул. Сатпаева, 90',
          'description': 'Бытовые услуги для дома и офиса: сантехника, электрика, ремонт и другие работы.',
          'phone': '+7 700 123 45 67',
          'whatsapp': '+7 700 123 45 67',
        },
      if (step == OnboardingStep.rejected) ...{
        'rejectionReason': 'Некорректные или неполные данные о компании.',
        'corrections': [
          'Укажите актуальный адрес компании.',
          'Добавьте описание услуг (не менее 20 символов).',
          'Загрузите логотип компании (по желанию).',
        ],
      },
      'submittedAt': '2026-12-08T14:32:00Z',
    };

Widget _onboarding(OnboardingStep step) => OnboardingFlow(
      api: _onboardingApi(_applicationFor(step)),
      onSignOut: () async {},
      cabinet: (_) => const SizedBox.shrink(),
    );

FakeApi _api() {
  final a = FakeApi([
    Order(id: 'o1', status: OrderStatus.pending, serviceTitle: 'Замена смесителя', slot: DateTime(2026, 12, 14, 18), street: 'пр. Аль-Фараби, 77/8', apartment: '12', version: 1),
    Order(id: 'o2', status: OrderStatus.confirmed, serviceTitle: 'Установка розетки', slot: DateTime(2026, 12, 15, 10), street: 'ул. Достык, 5', apartment: '3', note: 'Второй подъезд', version: 1),
    Order(id: 'o3', status: OrderStatus.assigned, serviceTitle: 'Прочистка засора', slot: DateTime(2026, 12, 16, 14), street: 'ул. Сатпаева, 20', apartment: '7', specialistId: 'sp1', specialistName: 'Ерлан', version: 2),
  ], team: const [
    Specialist(id: 'sp1', name: 'Ерлан Нурланов', linked: true, active: true, phone: '+7 700 123 45 67', specialtyRu: 'Сантехник', experienceYears: 7),
    Specialist(id: 'sp2', name: 'Айдар Серик', linked: true, active: true, specialtyRu: 'Электрик', experienceYears: 4),
  ]);
  return a;
}

FakeServices _svc() => FakeServices([
      const OfferService(id: 's1', title: 'Замена смесителя', summary: 'Замена с материалами', priceFrom: 8000, masterName: 'Ерлан', included: ['Демонтаж'], workStart: '09:00', workEnd: '18:00', slotMinutes: 60, active: true, categoryId: 'c1'),
      const OfferService(id: 's2', title: 'Установка розетки', summary: 'Скрытая проводка', priceFrom: 3500, masterName: 'Айдар', included: [], workStart: '09:00', workEnd: '18:00', slotMinutes: 60, active: false, categoryId: 'c1'),
    ]);

/// Opt-in design captures (see test/support/shot.dart); no-ops without env vars.
void main() {
  testWidgets('capture splash', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'splash', const SplashScreen(), settle: (t) async {
      await t.runAsync(() async {
        await precacheImage(const AssetImage('assets/welcome_briefcase.png'), t.element(find.byType(SplashScreen)));
      });
      await t.pumpAndSettle();
    });
  });

  testWidgets('capture orders list', skip: !shotsEnabled, (t) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    Order o(String id, OrderStatus st, String num, String title, String street, int price, DateTime slot) => Order(
        id: id, status: st, serviceId: 'svc', serviceTitle: title, slot: slot, street: street, apartment: '-', version: 1,
        orderNumber: num, priceType: 'fixed', priceFrom: price, currency: 'KZT');
    final a = FakeApi([
      o('l1', OrderStatus.pending, 'HS-45828', 'Замена смесителя', 'Алматы, ул. Абая, 150', 18000, today.add(const Duration(hours: 14, minutes: 20))),
      o('l2', OrderStatus.inProgress, 'HS-45824', 'Установка розетки', 'Алматы, ул. Сатпаева, 45', 12000, today.add(const Duration(hours: 13, minutes: 5))),
      o('l3', OrderStatus.confirmed, 'HS-45819', 'Покраска стен', 'Алматы, пр. Достык, 98', 85000, today.add(const Duration(hours: 11, minutes: 30))),
      o('l4', OrderStatus.completed, 'HS-45817', 'Устранение протечки', 'Алматы, ул. Навои, 23', 15000, today.subtract(const Duration(hours: 4, minutes: 50))),
      o('l5', OrderStatus.completed, 'HS-45816', 'Замена автомата', 'Алматы, ул. Жандосова, 77', 22000, today.subtract(const Duration(hours: 6, minutes: 20))),
    ]);
    await captureScreen(t, 'orders_list', HomeShell(api: a, services: _svc(), onSignOut: () {}), settle: (t) async {
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('tab-queue')));
      await t.pumpAndSettle();
    });
  });

  for (final tab in ['overview', 'queue', 'services', 'team', 'profile']) {
    testWidgets('capture tab $tab', skip: !shotsEnabled, (t) async {
      await captureScreen(t, 'tab_$tab', HomeShell(api: _api(), services: _svc(), onSignOut: () {}), settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(Key('tab-$tab')));
        await t.pumpAndSettle();
      });
    });
  }

  testWidgets('capture order detail', skip: !shotsEnabled, (t) async {
    final a = _api();
    final o = Order(id: 'o9', status: OrderStatus.accepted, serviceId: 'svc1', serviceTitle: 'Замена смесителя', slot: DateTime(2026, 12, 14, 15), slotMinutes: 120, street: 'Алматы, ул. Абая, 150', apartment: '32', note: 'Старый смеситель течёт, нужно заменить на новый.', version: 2, specialistId: 'sp1', specialistName: 'Ерлан К.', orderNumber: 'HS-45829', priceType: 'fixed', priceFrom: 18000, currency: 'KZT', customerName: 'Ануар М.');
    await captureScreen(t, 'order_detail', OrderScreen(order: o, api: a));
  });

  testWidgets('capture incoming order', skip: !shotsEnabled, (t) async {
    final a = _api();
    await captureScreen(t, 'order_incoming', incomingOrderFixture(a));
  });

  testWidgets('capture team stats', skip: !shotsEnabled, (t) async {
    final a = _api();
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
    final a = _api();
    a.days = [for (var weekday = 1; weekday <= 6; weekday++) WorkDay(weekday: weekday, start: '09:00', end: '19:00')];
    a.statsById['sp1'] = const SpecialistStats(specialistId: 'sp1', completedOrders: 342, activeOrders: 2, publishedReviews: 126, ratingAvg: 4.9);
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
    await captureScreen(t, 'activity_week', EmployeeActivityScreen(api: a, specialist: sp0, initialMonth: DateTime(2026, 12, 16)));
  });

  testWidgets('capture disputes', skip: !shotsEnabled, (t) async {
    final a = _api();
    final now = DateTime.now();
    a.disputeListData = [
      PartnerDisputeItem(id: 'd1', bookingId: 'o1', orderNumber: 'HS-45829', serviceTitle: 'Замена смесителя', reason: 'quality', description: 'Протекает смеситель после замены', status: DisputeStatus.open, createdAt: now.copyWith(hour: 16, minute: 42)),
      PartnerDisputeItem(id: 'd2', bookingId: 'o2', orderNumber: 'HS-45790', serviceTitle: 'Установка розетки', reason: 'price', description: 'Клиент оспаривает итоговую сумму', status: DisputeStatus.resolved, createdAt: now.copyWith(hour: 12, minute: 10)),
      PartnerDisputeItem(id: 'd3', bookingId: 'o3', orderNumber: 'HS-45631', serviceTitle: 'Ремонт унитаза', reason: 'no_show', description: 'Мастер не приехал в согласованное время', status: DisputeStatus.rejected, createdAt: now.subtract(const Duration(days: 1)).copyWith(hour: 14, minute: 5)),
    ];
    await captureScreen(t, 'disputes', DisputesScreen(api: a));
  });

  testWidgets('capture specialist schedule', skip: !shotsEnabled, (t) async {
    final a = _api();
    a.specialistScheduleData['sp1'] = [
      for (var weekday = 1; weekday <= 5; weekday++) WorkDay(weekday: weekday, start: '09:00', end: '19:00'),
      const WorkDay(weekday: 6, start: '10:00', end: '18:00'),
    ];
    const sp = Specialist(id: 'sp1', name: 'Ерлан Ахметов', linked: true, active: true, specialtyRu: 'Сантехник', experienceYears: 5);
    await captureScreen(t, 'specialist_schedule', SpecialistScheduleScreen(api: a, specialist: sp));
  });

  testWidgets('capture service published', skip: !shotsEnabled, (t) async {
    final svc = _svc();
    final offer = (await svc.list()).first;
    await captureScreen(t, 'service_published', ServicePublishedScreen(api: svc, offer: offer));
  });

  testWidgets('capture service categories', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'service_categories', ServiceCategoriesScreen(api: _svc()));
  });

  testWidgets('capture service details', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'service_details', HomeShell(api: _api(), services: _svc(), onSignOut: () {}), settle: (t) async {
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('tab-services')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('service-s1')));
      await t.pumpAndSettle();
    });
  });

  testWidgets('capture service edit', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'service_edit', HomeShell(api: _api(), services: _svc(), onSignOut: () {}), settle: (t) async {
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('tab-services')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('service-s1')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('svc-details-edit')));
      await t.pumpAndSettle();
    });
  });

  testWidgets('capture decline', skip: !shotsEnabled, (t) async {
    final rich = Order(
      id: 'o23',
      status: OrderStatus.pending,
      serviceTitle: 'Замена смесителя',
      slot: DateTime.now().copyWith(hour: 15, minute: 0, second: 0, millisecond: 0, microsecond: 0),
      slotMinutes: 120,
      street: 'Алматы, ул. Абая, 150',
      apartment: '32',
      version: 1,
      serviceId: 's1',
      orderNumber: 'HS-45829',
      priceType: 'fixed',
      priceFrom: 18000,
      currency: 'KZT',
    );
    await captureScreen(t, 'decline', OrderScreen(order: rich, api: _api()), settle: (t) async {
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('action-decline')));
      await t.pumpAndSettle();
    });
  });

  testWidgets('capture notifications', skip: !shotsEnabled, (t) async {
    final a = _api();
    final now = DateTime.now();
    a.feedData = Feed(unread: 2, items: [
      FeedItem(id: 1, bookingId: 'o1', serviceTitle: 'Замена смесителя', action: 'create', status: 'pending', at: now.copyWith(hour: 14, minute: 26), read: false),
      FeedItem(id: 2, bookingId: 'o2', serviceTitle: 'Установка розетки', action: 'completion_confirmed', status: 'completed', at: now.copyWith(hour: 13, minute: 10), read: true),
      FeedItem(id: 3, bookingId: 'o3', serviceTitle: 'Прочистка засора', action: 'confirm', status: 'confirmed', at: now.copyWith(hour: 12, minute: 37), read: false),
      FeedItem(id: 4, bookingId: 'o1', serviceTitle: 'Замена смесителя', action: 'decline', status: 'declined', at: now.subtract(const Duration(days: 1)).copyWith(hour: 19, minute: 48), read: true),
    ]);
    await captureScreen(t, 'notifications', HomeShell(api: a, services: _svc(), onSignOut: () {}), settle: (t) async {
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('tab-notifications')));
      await t.pumpAndSettle();
    });
  });

  testWidgets('capture assign picker', skip: !shotsEnabled, (t) async {
    final seeded = _api();
    seeded.statsById['sp1'] = const SpecialistStats(specialistId: 'sp1', completedOrders: 124, activeOrders: 1, publishedReviews: 126, ratingAvg: 4.9);
    seeded.statsById['sp2'] = const SpecialistStats(specialistId: 'sp2', completedOrders: 98, activeOrders: 0, publishedReviews: 40, ratingAvg: 4.8);
    final confirmed = Order(
      id: 'o21',
      status: OrderStatus.confirmed,
      serviceTitle: 'Замена смесителя',
      slot: DateTime.now().copyWith(hour: 15, minute: 0, second: 0, millisecond: 0, microsecond: 0),
      slotMinutes: 120,
      street: 'Алматы, ул. Абая, 150',
      apartment: '32',
      version: 1,
      serviceId: 's1',
      orderNumber: 'HS-45829',
      priceType: 'fixed',
      priceFrom: 18000,
      currency: 'KZT',
    );
    await captureScreen(t, 'assign_picker', OrderScreen(order: confirmed, api: seeded), settle: (t) async {
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('action-assign')));
      await t.pumpAndSettle();
    });
  });

  testWidgets('capture reschedule', skip: !shotsEnabled, (t) async {
    final a = _api();
    a.slotData = [
      OrderSlot(start: '2026-12-16T10:00:00+05:00', at: DateTime(2026, 12, 16, 10), available: true),
      OrderSlot(start: '2026-12-16T12:00:00+05:00', at: DateTime(2026, 12, 16, 12), available: true),
      OrderSlot(start: '2026-12-16T14:00:00+05:00', at: DateTime(2026, 12, 16, 14), available: false),
      OrderSlot(start: '2026-12-16T16:00:00+05:00', at: DateTime(2026, 12, 16, 16), available: true),
    ];
    final assigned = Order(
      id: 'o26',
      status: OrderStatus.assigned,
      serviceTitle: 'Замена смесителя',
      slot: DateTime.now().copyWith(hour: 15, minute: 0, second: 0, millisecond: 0, microsecond: 0),
      slotMinutes: 120,
      street: 'Алматы, ул. Абая, 150',
      apartment: '32',
      version: 2,
      serviceId: 's1',
      specialistId: 'sp1',
      specialistName: 'Ерлан К.',
      orderNumber: 'HS-45829',
      priceType: 'fixed',
      priceFrom: 18000,
      currency: 'KZT',
    );
    await captureScreen(t, 'reschedule', OrderScreen(order: assigned, api: a), settle: (t) async {
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('action-reschedule')));
      await t.pumpAndSettle();
    });
  });

  testWidgets('capture add employee', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'add_employee', HomeShell(api: _api(), services: _svc(), onSignOut: () {}), settle: (t) async {
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('tab-team')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('add-specialist')));
      await t.pumpAndSettle();
    });
  });

  testWidgets('capture edit employee', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'edit_employee', HomeShell(api: _api(), services: _svc(), onSignOut: () {}), settle: (t) async {
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('tab-team')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('specialist-sp1')));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.byKey(const Key('employee-edit')), 120);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('employee-edit')));
      await t.pumpAndSettle();
    });
  });

  testWidgets('capture employee reviews', skip: !shotsEnabled, (t) async {
    final a = _api();
    a.orders.add(Order(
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
    ));
    a.feedbackById['o9'] = OrderFeedback(
      review: OrderReview(rating: 5, comment: 'Быстро приехал, качественно установил смеситель. Всё аккуратно, спасибо!', createdAt: DateTime(2026, 12, 18, 12)),
    );
    final sp = (await a.specialists()).first;
    await captureScreen(t, 'employee_reviews', EmployeeReviewsScreen(api: a, specialist: sp));
  });

  testWidgets('capture order history', skip: !shotsEnabled, (t) async {
    final a = _api();
    final now = DateTime.now().copyWith(second: 0, millisecond: 0, microsecond: 0);
    a.eventData = [
      OrderEvent(action: 'create', toStatus: 'pending', actorRole: 'consumer', at: now.copyWith(hour: 14, minute: 20)),
      OrderEvent(action: 'confirm', fromStatus: 'pending', toStatus: 'confirmed', actorRole: 'business', at: now.copyWith(hour: 14, minute: 32)),
      OrderEvent(action: 'assign', fromStatus: 'confirmed', toStatus: 'assigned', actorRole: 'business', at: now.copyWith(hour: 14, minute: 36)),
      OrderEvent(action: 'estimate_approved', fromStatus: 'in_progress', toStatus: 'in_progress', actorRole: 'consumer', at: now.copyWith(hour: 14, minute: 50)),
      OrderEvent(action: 'complete', fromStatus: 'in_progress', toStatus: 'completed', actorRole: 'pro', at: now.copyWith(hour: 16, minute: 45)),
      OrderEvent(action: 'completion_confirmed', fromStatus: 'completed', toStatus: 'completed', actorRole: 'consumer', at: now.copyWith(hour: 17, minute: 0)),
    ];
    a.photoList = [
      OrderPhoto(id: 'p1', kind: 'before', sizeBytes: 2048),
      OrderPhoto(id: 'p2', kind: 'after', sizeBytes: 4096),
    ];
    final done = Order(
      id: 'o29',
      status: OrderStatus.completed,
      serviceTitle: 'Замена смесителя',
      slot: now.copyWith(hour: 15),
      slotMinutes: 120,
      street: 'Алматы, ул. Абая, 150',
      apartment: '32',
      version: 3,
      serviceId: 's1',
      specialistId: 'sp1',
      orderNumber: 'HS-45829',
      priceType: 'fixed',
      priceFrom: 18000,
      currency: 'KZT',
    );
    await captureScreen(t, 'order_history', OrderHistoryScreen(api: a, order: done));
  });

  testWidgets('capture estimate detail', skip: !shotsEnabled, (t) async {
    final a = _api();
    final created = DateTime.now().copyWith(hour: 14, minute: 32, second: 0, millisecond: 0, microsecond: 0);
    final estimate = OrderEstimate(
      id: 'e25',
      extra: false,
      title: 'Замена смесителя',
      amountTenge: 18000,
      status: EstimateStatus.proposed,
      createdAt: created,
      lines: [
        EstimateLine(id: 'l1', kind: 'service', title: 'Замена смесителя', qty: 1, unit: 'шт', unitPriceTenge: 12000, lineTotalTenge: 12000, position: 0),
        EstimateLine(id: 'l2', kind: 'material', title: 'Смеситель', qty: 1, unit: 'шт', unitPriceTenge: 6000, lineTotalTenge: 6000, position: 1),
      ],
    );
    a.estimateData = [estimate];
    final assigned = Order(
      id: 'o25',
      status: OrderStatus.assigned,
      serviceTitle: 'Замена смесителя',
      slot: DateTime.now().copyWith(hour: 15, minute: 0, second: 0, millisecond: 0, microsecond: 0),
      slotMinutes: 120,
      street: 'Алматы, ул. Абая, 150',
      apartment: '32',
      version: 2,
      serviceId: 's1',
      specialistId: 'sp1',
      orderNumber: 'HS-45829',
      priceType: 'fixed',
      priceFrom: 18000,
      currency: 'KZT',
    );
    await captureScreen(t, 'estimate_detail', EstimateDetailScreen(api: a, order: assigned, estimate: estimate));
  });

  testWidgets('capture confirm sheet', skip: !shotsEnabled, (t) async {
    final pending = Order(
      id: 'o19',
      status: OrderStatus.pending,
      serviceTitle: 'Замена смесителя',
      slot: DateTime.now().copyWith(hour: 15, minute: 0, second: 0, millisecond: 0, microsecond: 0),
      slotMinutes: 120,
      street: 'Алматы, ул. Абая, 150',
      apartment: '32',
      version: 1,
      serviceId: 's1',
      orderNumber: 'HS-45829',
      priceType: 'fixed',
      priceFrom: 18000,
      currency: 'KZT',
    );
    await captureScreen(t, 'confirm_sheet', OrderScreen(order: pending, api: _api()), settle: (t) async {
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('action-confirm')));
      await t.pumpAndSettle();
    });
  });

  testWidgets('capture execution progress', skip: !shotsEnabled, (t) async {
    final a = _api();
    final now = DateTime.now().copyWith(second: 0, millisecond: 0, microsecond: 0);
    a.eventData = [
      OrderEvent(action: 'create', toStatus: 'pending', actorRole: 'consumer', at: now.copyWith(hour: 14, minute: 20)),
      OrderEvent(action: 'confirm', fromStatus: 'pending', toStatus: 'confirmed', actorRole: 'business', at: now.copyWith(hour: 14, minute: 32)),
      OrderEvent(action: 'assign', fromStatus: 'confirmed', toStatus: 'assigned', actorRole: 'business', at: now.copyWith(hour: 14, minute: 36)),
      OrderEvent(action: 'accept', fromStatus: 'assigned', toStatus: 'accepted', actorRole: 'pro', at: now.copyWith(hour: 15, minute: 0)),
    ];
    a.photoList = const [OrderPhoto(id: 'p1', kind: 'before', sizeBytes: 2048), OrderPhoto(id: 'p2', kind: 'after', sizeBytes: 4096)];
    final assigned = Order(
      id: 'o24',
      status: OrderStatus.accepted,
      serviceTitle: 'Замена смесителя',
      slot: now.copyWith(hour: 15),
      slotMinutes: 120,
      street: 'Алматы, ул. Абая, 150',
      apartment: '32',
      note: 'Замена смесителя, проверка герметичности.',
      version: 3,
      serviceId: 's1',
      specialistId: 'sp1',
      specialistName: 'Ерлан К.',
      orderNumber: 'HS-45829',
      priceType: 'fixed',
      priceFrom: 18000,
      currency: 'KZT',
      customerName: 'Ануар М.',
    );
    await captureScreen(t, 'execution', OrderScreen(order: assigned, api: a));
  });

  testWidgets('capture cancelled order', skip: !shotsEnabled, (t) async {
    final cancelled = Order(
      id: 'o30',
      status: OrderStatus.cancelled,
      serviceTitle: 'Замена смесителя',
      slot: DateTime.now().copyWith(hour: 15, minute: 0, second: 0, millisecond: 0, microsecond: 0),
      slotMinutes: 120,
      street: 'Алматы, ул. Абая, 150',
      apartment: '32',
      version: 2,
      serviceId: 's1',
      orderNumber: 'HS-45829',
      priceType: 'fixed',
      priceFrom: 18000,
      currency: 'KZT',
      cancelledBy: 'consumer',
      cancelReasonCategory: 'changed_plans',
    );
    await captureScreen(t, 'cancelled', OrderScreen(order: cancelled, api: _api()));
  });

  testWidgets('capture deactivate sheet', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'deactivate_sheet', HomeShell(api: _api(), services: _svc(), onSignOut: () {}), settle: (t) async {
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('tab-services')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('service-s1')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('svc-details-toggle')));
      await t.pumpAndSettle();
    });
  });

  testWidgets('capture category detail', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'category_detail', ServiceCategoriesScreen(api: _svc()), settle: (t) async {
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('category-c1')));
      await t.pumpAndSettle();
    });
  });

  testWidgets('capture employee orders', skip: !shotsEnabled, (t) async {
    final a = _api();
    final sp = (await a.specialists()).first;
    await captureScreen(t, 'employee_orders', EmployeeScreen(api: a, specialist: sp), settle: (t) async {
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.byKey(const Key('employee-orders')), 120);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('employee-orders')));
      await t.pumpAndSettle();
    });
  });

  testWidgets('capture company edit', skip: !shotsEnabled, (t) async {
    await captureScreen(
      t,
      'company_edit',
      CompanyEditScreen(
        api: OnboardingApi(baseUrl: 'https://invalid.test', send: (_) async => throw StateError('no network in capture')),
        initial: const CompanyProfile(
          tradeName: 'ZANGAR Services',
          legalName: 'ТОО «ZANGAR Services»',
          sector: 'Бытовые услуги',
          description: 'Сантехника, электрика, ремонт',
          city: 'Алматы',
          phone: '+7 701 123 45 67',
          address: 'г. Алматы, ул. Толе би, 123',
          status: 'ACTIVE',
        ),
      ),
    );
  });

  testWidgets('capture activate dialog', skip: !shotsEnabled, (t) async {
    const inactive = Specialist(id: 'sp9', name: 'Тимур С.', linked: true, active: false, specialtyRu: 'Сантехник');
    await captureScreen(t, 'activate_dialog', EmployeeScreen(api: _api(), specialist: inactive), settle: (t) async {
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.byKey(const Key('employee-toggle')), 120);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('employee-toggle')));
      await t.pumpAndSettle();
    });
  });

  testWidgets('capture invite', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'invite', HomeShell(api: _api(), services: _svc(), onSignOut: () {}), settle: (t) async {
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('tab-team')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('team-menu')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('team-invite')));
      await t.pumpAndSettle();
    });
  });

  testWidgets('capture service stats card', skip: !shotsEnabled, (t) async {
    final svc = _svc();
    final offer = (await svc.list()).first;
    await captureScreen(t, 'service_stats_card', ServiceEditScreen(api: svc, existing: offer), settle: (t) async {
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.byKey(const Key('service-stats')), 120, scrollable: find.byType(Scrollable).first);
      await t.pumpAndSettle();
    });
  });

  testWidgets('capture dispute detail', skip: !shotsEnabled, (t) async {
    final a = _api();
    final now = DateTime.now().copyWith(second: 0, millisecond: 0, microsecond: 0);
    a.disputeThreads['o32:d1'] = [
      ThreadMessage(
        id: 'm1',
        authorRole: 'consumer',
        body: 'Смеситель начал протекать после замены, под раковиной лужа.',
        photos: [ThreadPhoto(id: 'tp1', contentType: 'image/jpeg', sizeBytes: 4096, status: 'uploaded', createdAt: now)],
        createdAt: now.copyWith(hour: 14, minute: 20),
      ),
      ThreadMessage(
        id: 'm2',
        authorRole: 'business',
        body: 'Готовы выехать повторно и устранить протечку по гарантии.',
        photos: const [],
        createdAt: now.copyWith(hour: 14, minute: 48),
      ),
    ];
    await captureScreen(
      t,
      'dispute_detail',
      DisputeDetailScreen(
        api: a,
        bookingId: 'o32',
        disputeId: 'd1',
        orderNumber: 'HS-45829',
        serviceTitle: 'Замена смесителя',
        priceLabel: '18 000 ₸',
        reason: 'quality',
        description: 'Протечка после замены смесителя',
        status: DisputeStatus.open,
        createdAt: now.copyWith(hour: 14, minute: 20),
      ),
    );
  });

  testWidgets('capture sign in', skip: !shotsEnabled, (t) async {
    final auth = BizAuth(session: _CaptureSession());
    addTearDown(auth.dispose);
    await captureScreen(t, 'sign_in', SignInScreen(auth: auth, settings: AppSettings()), settle: (t) async {
      await t.runAsync(() async {
        await precacheImage(const AssetImage('assets/onboarding/storefront.png'), t.element(find.byType(SignInScreen)));
      });
      await t.pumpAndSettle();
    });
  });

  testWidgets('capture otp', skip: !shotsEnabled, (t) async {
    final auth = BizAuth(session: _CaptureSession());
    addTearDown(auth.dispose);
    await captureScreen(t, 'otp', SignInScreen(auth: auth, settings: AppSettings()), settle: (t) async {
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('phone-field')), '7001234567'); await t.pump();
      await t.tap(find.byKey(const Key('phone-submit')));
      await t.pumpAndSettle();
      await t.runAsync(() async {
        await precacheImage(const AssetImage('assets/onboarding/otp.png'), t.element(find.byType(SignInScreen)));
      });
      await t.pumpAndSettle();
    });
  });

  testWidgets('capture onboarding representative', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'onboarding_representative', _onboarding(OnboardingStep.representative));
  });

  testWidgets('capture onboarding company', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'onboarding_company', _onboarding(OnboardingStep.company), settle: (t) async {
      await t.runAsync(() async {
        await precacheImage(const AssetImage('assets/onboarding/active.png'), t.element(find.byType(OnboardingFlow)));
      });
      await t.pumpAndSettle();
    });
  });

  testWidgets('capture onboarding profile', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'onboarding_profile', _onboarding(OnboardingStep.profile));
  });

  testWidgets('capture onboarding review', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'onboarding_review', _onboarding(OnboardingStep.review));
  });

  testWidgets('capture onboarding pending', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'onboarding_pending', _onboarding(OnboardingStep.pending), settle: (t) async {
      await t.runAsync(() async {
        await precacheImage(const AssetImage('assets/onboarding/pending.png'), t.element(find.byType(OnboardingFlow)));
      });
      await t.pumpAndSettle();
    });
  });

  testWidgets('capture onboarding rejected', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'onboarding_rejected', _onboarding(OnboardingStep.rejected), settle: (t) async {
      await t.runAsync(() async {
        await precacheImage(const AssetImage('assets/onboarding/rejected.png'), t.element(find.byType(OnboardingFlow)));
      });
      await t.pumpAndSettle();
    });
  });

  testWidgets('capture onboarding active', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'onboarding_active', _onboarding(OnboardingStep.active), settle: (t) async {
      await t.runAsync(() async {
        await precacheImage(const AssetImage('assets/onboarding/active.png'), t.element(find.byType(OnboardingFlow)));
      });
      await t.pumpAndSettle();
    });
  });

  testWidgets('capture home', skip: !shotsEnabled, (t) async {
    await captureScreen(
      t,
      'home',
      OverviewScreen(
        api: _api(),
        services: _svc(),
        openQueue: () {},
        openServices: () {},
        openTeam: () {},
        openProfile: () {},
        openNotifications: () {},
        companyLoader: (_) async => const CompanyProfile(tradeName: 'Мастер Сервис Алматы', status: 'ACTIVE'),
      ),
    );
  });

  testWidgets('capture order photos', skip: !shotsEnabled, (t) async {
    final a = _api();
    final now = DateTime.now();
    a.photoList = [
      for (var i = 0; i < 3; i++) OrderPhoto(id: 'b$i', kind: 'before', sizeBytes: 2048),
      for (var i = 0; i < 4; i++) OrderPhoto(id: 'a$i', kind: 'after', sizeBytes: 4096),
    ];
    final done = Order(
      id: 'o27',
      status: OrderStatus.completed,
      serviceTitle: 'Замена смесителя',
      slot: now.copyWith(hour: 15, minute: 0, second: 0, millisecond: 0, microsecond: 0),
      slotMinutes: 120,
      street: 'Алматы, ул. Абая, 150',
      apartment: '32',
      version: 3,
      serviceId: 's1',
      specialistId: 'sp1',
      orderNumber: 'HS-45829',
      priceType: 'fixed',
      priceFrom: 18000,
      currency: 'KZT',
    );
    await captureScreen(t, 'order_photos', OrderPhotosScreen(api: a, order: done));
  });

  testWidgets('capture pro link', skip: !shotsEnabled, (t) async {
    final a = _api();
    final sp = (await a.specialists()).first;
    await captureScreen(t, 'pro_link', EmployeeScreen(api: a, specialist: sp), settle: (t) async {
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.byKey(const Key('employee-pro-card')), 120);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('employee-pro-card')));
      await t.pumpAndSettle();
    });
  });

  testWidgets('capture service status', skip: !shotsEnabled, (t) async {
    final svc = _svc();
    final offer = (await svc.list()).first;
    await captureScreen(t, 'service_status', ServiceStatusScreen(api: svc, offer: offer, categoryName: 'Сантехника'));
  });

  testWidgets('capture order accepted', skip: !shotsEnabled, (t) async {
    final confirmed = Order(
      id: 'o20',
      status: OrderStatus.confirmed,
      serviceTitle: 'Замена смесителя',
      slot: DateTime.now().copyWith(hour: 15, minute: 0, second: 0, millisecond: 0, microsecond: 0),
      slotMinutes: 120,
      street: 'Алматы, ул. Абая, 150',
      apartment: '32',
      version: 2,
      serviceId: 's1',
      orderNumber: 'HS-45829',
      priceType: 'fixed',
      priceFrom: 18000,
      currency: 'KZT',
      customerName: 'Ануар М.',
    );
    await captureScreen(
      t,
      'order_accepted',
      OrderAcceptedScreen(order: confirmed, onAssign: () async {}, onCall: () async {}),
    );
  });

  testWidgets('capture today', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'today', TodayScreen(api: _api(), now: DateTime(2026, 12, 14, 12)));
  });

  testWidgets('capture company hub', skip: !shotsEnabled, (t) async {
    final screen = ProfileScreen(
      settings: AppSettings(),
      onSignOut: () {},
      onOpenNotifications: () {},
      onOpenReviews: () {},
      onOpenDisputes: () {},
      onEditCompany: (_) async => false,
      companyLoader: (_) async => const CompanyProfile(
        tradeName: 'ZANGAR Services',
        legalName: 'ТОО «ZANGAR Services»',
        sector: 'Бытовые услуги',
        description: 'Сантехника, электрика, ремонт',
        city: 'Алматы',
        phone: '+7 701 123 45 67',
        address: 'г. Алматы, ул. Толе би, 123',
        status: 'ACTIVE',
      ),
      scheduleLoader: () async => [for (var d = 1; d <= 6; d++) WorkDay(weekday: d, start: '09:00', end: '19:00')],
    );
    await captureScreen(t, 'company_hub', screen);
  });

  for (var step = 0; step < 5; step++) {
    testWidgets('capture wizard step ${step + 1}', skip: !shotsEnabled, (t) async {
      Future<void> next() async {
        await t.tap(find.byKey(const Key('wiz-next')));
        await t.pumpAndSettle();
      }

      await captureScreen(t, 'wiz_${step + 1}', ServiceWizardScreen(api: _svc()), settle: (t) async {
        await t.pumpAndSettle();
        if (step == 0) {
          await t.tap(find.byKey(const Key('wiz-category-c1')));
          await t.pumpAndSettle();
          return;
        }
        await t.tap(find.byKey(const Key('wiz-category-c1')));
        await t.pumpAndSettle();
        await next();
        await t.enterText(find.byKey(const Key('svc-title')), 'Замена смесителя');
        await t.enterText(find.byKey(const Key('svc-summary')), 'Демонтаж старого смесителя, установка нового, подключение и проверка на протечки.');
        await t.enterText(find.byKey(const Key('svc-master')), 'Ерлан');
        if (step == 1) {
          await t.pumpAndSettle();
          return;
        }
        await next();
        await t.enterText(find.byKey(const Key('svc-price')), '8000');
        if (step == 2) {
          await t.pumpAndSettle();
          return;
        }
        await next();
        if (step == 3) return;
        await next();
      });
    });
  }
}
