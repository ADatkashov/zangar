import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/onboarding/onboarding_api.dart';
import 'package:zangar_business/services/services_api.dart';
import 'package:zangar_business/shell/app_settings.dart';
import 'package:zangar_business/shell/company_edit_screen.dart';
import 'package:zangar_business/shell/company_profile.dart';
import 'package:zangar_business/shell/profile_screen.dart';
import 'package:zangar_business/shell/splash.dart';
import 'package:zangar_business/ui/home_shell.dart';
import 'package:zangar_business/ui/overview_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'support/shot.dart';
import 'capture_fixtures.dart';
import 'service_fixtures.dart' show FakeServices;

void registerWorkspaceCaptures() {
  testWidgets('capture splash', skip: !shotsEnabled, (t) async {
    await captureScreen(
      t,
      'splash',
      const SplashScreen(),
      settle: (t) async {
        await t.runAsync(() async {
          await precacheImage(const AssetImage('assets/welcome_briefcase.png'), t.element(find.byType(SplashScreen)));
        });
        await t.pumpAndSettle();
      },
    );
  });

  for (final tab in ['overview', 'queue', 'services', 'team', 'profile']) {
    testWidgets('capture tab $tab', skip: !shotsEnabled, (t) async {
      await captureScreen(
        t,
        'tab_$tab',
        HomeShell(
          api: captureOrdersApi()..statsData = const SpecialistStats(specialistId: 'sp1', completedOrders: 28, activeOrders: 1, publishedReviews: 12, ratingAvg: 4.9),
          services: captureServicesApi(),
          onSignOut: () {},
        ),
        settle: (t) async {
          await t.pumpAndSettle();
          await t.tap(find.byKey(Key('tab-$tab')));
          await t.pumpAndSettle();
        },
      );
    });
  }

  testWidgets('capture notifications', skip: !shotsEnabled, (t) async {
    final a = captureOrdersApi();
    final now = DateTime.now();
    a.feedData = Feed(
      unread: 2,
      items: [
        FeedItem(
          id: 1,
          orderNumber: 'HS-45828',
          bookingId: 'o1',
          serviceTitle: 'Замена смесителя',
          action: 'create',
          status: 'pending',
          at: now.copyWith(hour: 14, minute: 26),
          read: false,
        ),
        FeedItem(
          id: 2,
          orderNumber: 'HS-45819',
          bookingId: 'o2',
          serviceTitle: 'Установка розетки',
          action: 'completion_confirmed',
          status: 'completed',
          at: now.copyWith(hour: 13, minute: 10),
          read: true,
        ),
        FeedItem(
          id: 3,
          orderNumber: 'HS-45824',
          bookingId: 'o3',
          serviceTitle: 'Прочистка засора',
          action: 'confirm',
          status: 'confirmed',
          at: now.copyWith(hour: 12, minute: 37),
          read: false,
        ),
        FeedItem(
          id: 4,
          orderNumber: 'HS-45820',
          bookingId: 'o1',
          serviceTitle: 'Замена смесителя',
          action: 'decline',
          status: 'declined',
          at: now.subtract(const Duration(days: 1)).copyWith(hour: 19, minute: 48),
          read: true,
        ),
      ],
    );
    await captureScreen(
      t,
      'notifications',
      HomeShell(api: a, services: captureServicesApi(), onSignOut: () {}),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('tab-notifications')));
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture company edit', skip: !shotsEnabled, (t) async {
    await captureScreen(
      t,
      'company_edit',
      CompanyEditScreen(
        api: OnboardingApi(
          baseUrl: 'https://invalid.test',
          send: (build) async {
            if (!build().url.path.endsWith('/business-onboarding')) throw StateError('no network in capture');
            return http.Response('{"company":{"legalForm":"LLP","registrationNumber":"220540012345"}}', 200);
          },
        ),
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

  testWidgets('capture home', skip: !shotsEnabled, (t) async {
    final now = DateTime.now();
    Order order(String id, OrderStatus status, String number, String title, int hour, int minute) => Order(
      id: id,
      status: status,
      serviceId: 'svc',
      serviceTitle: title,
      slot: DateTime(now.year, now.month, now.day, hour, minute),
      street: '-',
      apartment: '-',
      version: 1,
      orderNumber: number,
    );
    final api = captureOrdersApi()
      ..financeData = const PartnerFinance(currency: 'KZT', todayRevenueTenge: 156000, totalPayableTenge: 0, succeededPayments: 3, refundedTenge: 0);
    api.orders
      ..clear()
      ..addAll([
        order('h1', OrderStatus.inProgress, 'HS-45821', 'Замена розетки', 14, 20),
        order('h2', OrderStatus.pending, 'HS-45820', 'Установка розетки', 13, 5),
        order('h3', OrderStatus.completed, 'HS-45819', 'Замена автомата', 11, 30),
      ]);
    await captureScreen(
      t,
      'home',
      OverviewScreen(
        api: api,
        services: FakeServices(const [
          OfferService(id: 'svc', title: 'Замена розетки', summary: '', priceFrom: 8000, masterName: 'Ерлан', included: [], workStart: '09:00', workEnd: '18:00', slotMinutes: 60, active: true, categoryId: 'c1'),
        ]),
        openQueue: () {},
        openServices: () {},
        openTeam: () {},
        openProfile: () {},
        openNotifications: () {},
        companyLoader: (_) async => const CompanyProfile(tradeName: 'Мастер Сервис Алматы', status: 'ACTIVE'),
      ),
    );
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
}
