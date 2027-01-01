import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/onboarding/onboarding_api.dart';
import 'package:zangar_business/payments/payments_api.dart';
import 'package:zangar_business/shell/app_settings.dart';
import 'package:zangar_business/shell/company_edit_screen.dart';
import 'package:zangar_business/shell/company_profile.dart';
import 'package:zangar_business/shell/profile_screen.dart';
import 'package:zangar_business/shell/splash.dart';
import 'package:zangar_business/ui/home_shell.dart';
import 'package:zangar_business/ui/overview_screen.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_workspaces/zangar_workspaces.dart';

import 'support/payments_server.dart';
import 'support/shot.dart';
import 'capture_fixtures.dart';
import 'order_fixtures.dart' show FakeApi;
import 'service_fixtures.dart' show FakeServices;

class _Member implements MembershipProbe {
  @override
  Future<MembershipResult> check() async => const MembershipResult(Membership.member);
}

class _Memory implements WorkspaceStore {
  @override
  Future<String?> read(String key) async => null;
  @override
  Future<void> write(String key, String value) async {}
  @override
  Future<void> delete(String key) async {}
}

class _PayingApi extends FakeApi implements PaymentsProvider {
  _PayingApi(super.orders, this.server);
  final PaymentsServer server;
  @override
  PaymentsApi get payments => server.api;
}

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

  for (final tab in ['overview', 'queue', 'calendar', 'team', 'profile']) {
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

  testWidgets('capture order search', skip: !shotsEnabled, (t) async {
    final domains = WorkspaceController(store: _Memory(), modules: [
      for (final d in WorkspaceDomain.values) WorkspaceModule(domain: d, probe: _Member(), builder: (_) => const SizedBox()),
    ]);
    await domains.load();
    await captureScreen(
      t,
      'order_search',
      WorkspaceScope(controller: domains, child: HomeShell(api: captureOrdersApi(), services: captureServicesApi(), onSignOut: () {})),
      logical: const Size(390, 844),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('tab-queue')));
        await t.pumpAndSettle();
        await t.enterText(find.byKey(const Key('orders-search')), 'Сатпаева');
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture notifications', skip: !shotsEnabled, (t) async {
    final a = captureOrdersApi();
    final now = CityTime.now();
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
      logical: const Size(390, 844),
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
    final now = CityTime.now();
    Order order(String id, OrderStatus status, String title, int hour, {String? master, int? left, String street = 'ул. Жандосова, 58', String? customer}) => Order(
      id: id,
      status: status,
      serviceId: 'svc',
      serviceTitle: title,
      slot: DateTime(now.year, now.month, now.day, hour),
      street: street,
      apartment: '-',
      version: 1,
      specialistId: master == null ? null : 'sp1',
      specialistName: master,
      decisionDeadline: left == null ? null : now.add(Duration(minutes: left)),
      priceType: 'fixed',
      priceFrom: 8000,
      currency: 'KZT',
      customerName: customer,
    );
    final api = _PayingApi([
      order('h1', OrderStatus.pending, 'Замена смесителя', 14, left: 6, street: 'ул. Абая, 24', customer: 'Алия Н.'),
      order('h2', OrderStatus.pending, 'Розетка', 16, left: 24),
      order('h3', OrderStatus.completed, 'Монтаж люстры', 9, master: 'Ерлан С.'),
      order('h4', OrderStatus.inProgress, 'Ремонт проводки', 11, master: 'Данияр К.'),
      order('h5', OrderStatus.confirmed, 'Чистка кондиционера', 17),
    ], PaymentsServer(amount: 9500))
      ..financeData = const PartnerFinance(currency: 'KZT', todayRevenueTenge: 23000, totalPayableTenge: 0, succeededPayments: 3, refundedTenge: 0)
      ..feedData = const Feed(unread: 1, items: []);
    final domains = WorkspaceController(store: _Memory(), modules: [
      for (final d in WorkspaceDomain.values) WorkspaceModule(domain: d, probe: _Member(), builder: (_) => const SizedBox()),
    ]);
    await domains.load();
    Widget home() => WorkspaceScope(controller: domains, child: OverviewScreen(
      api: api,
      services: FakeServices(const []),
      openQueue: () {},
      openServices: () {},
      openTeam: () {},
      openProfile: () {},
      openNotifications: () {},
      companyLoader: (_) async => const CompanyProfile(tradeName: 'Мастер Сервис Алматы', status: 'ACTIVE', city: 'Алматы'),
    ));
    await captureScreen(t, 'home', home(), logical: const Size(390, 844));
    await captureScreen(t, 'home_dark', home(), logical: const Size(390, 844), mode: ThemeMode.dark);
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
