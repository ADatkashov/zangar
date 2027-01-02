import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/access/partner_access.dart';
import 'package:zangar_business/onboarding/onboarding_api.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/payments/payments_api.dart';
import 'package:zangar_business/shell/app_settings.dart';
import 'package:zangar_business/shell/app_settings_screen.dart';
import 'package:zangar_business/shell/company_edit_screen.dart';
import 'package:zangar_business/shell/company_profile.dart';
import 'package:zangar_business/shell/company_screen.dart';
import 'package:zangar_business/shell/profile_screen.dart';
import 'package:zangar_business/ui/dispute_detail_screen.dart';
import 'package:zangar_business/ui/disputes_screen.dart';
import 'package:zangar_business/ui/orders_scope.dart';
import 'package:zangar_business/ui/reviews_screen.dart';
import 'package:zangar_business/ui/payment_period_sheet.dart';
import 'package:zangar_business/ui/payment_settings_screen.dart';
import 'package:zangar_business/ui/payment_sheets.dart';
import 'package:zangar_business/ui/payments_screen.dart';
import 'package:zangar_design/zangar_design.dart' show Feed;

import 'order_fixtures.dart' show FakeApi;
import 'service_fixtures.dart';
import 'support/order_fixture.dart';
import 'support/payments_server.dart';
import 'support/shot.dart';

/// Captures of the V3.1 company frames (BZ-V3-110 … 134) on their 390x844 canvas.
const _frame = Size(390, 844);

class _HubApi extends FakeApi implements PaymentsProvider {
  _HubApi() : super([namedOrder(OrderStatus.completed, 'done1', 'Электрик')]) {
    feedbackById['done1'] = OrderFeedback(review: OrderReview(rating: 5, comment: '', createdAt: DateTime(2026, 12, 9)));
  }
  @override
  PaymentsApi get payments => PaymentsServer(amount: 418000).api;
}

const _company = CompanyProfile(
  tradeName: 'Мастер Дом',
  legalName: 'ТОО «Мастер Дом»',
  sector: 'Ремонт дома',
  city: 'Алматы',
  address: 'ул. Абая, 24',
  phone: '+7 700 123 45 67',
  whatsapp: '+7 700 123 45 67',
  status: 'ACTIVE',
  registration: (labelKey: 'companyBin', number: '000000000000'),
);

Widget pushed(Widget screen) => Navigator(
  onGenerateInitialRoutes: (_, _) => [
    MaterialPageRoute<void>(builder: (_) => const SizedBox.shrink()),
    MaterialPageRoute<void>(builder: (_) => screen),
  ],
);

void main() {
  for (final (mode, suffix) in [(ThemeMode.light, ''), (ThemeMode.dark, '-dark')]) {
    testWidgets('capture hub$suffix', skip: !shotsEnabled, (t) async {
      final api = _HubApi()
        ..feedData = Feed(unread: 1, items: const [])
        ..disputeListData = [
          PartnerDisputeItem(id: 'd1', bookingId: 'o1', reason: 'quality', description: 'x', status: DisputeStatus.open, createdAt: DateTime(2026, 12, 29)),
        ];
      await captureScreen(
        t,
        'bz-110$suffix',
        PartnerAccessScope(
          permissions: PartnerPermissions.open,
          child: OrdersScope(
            api: api,
            child: ProfileScreen(
              settings: AppSettings(),
              onSignOut: () {},
              companyLoader: (_) async => _company,
              onOpenPayments: () {},
              services: FakeServices([offer(), offer(id: 'o2')]),
              onOpenServices: () {},
              onOpenReviews: () {},
              onOpenDisputes: () {},
              onOpenNotifications: () {},
            ),
          ),
        ),
        logical: _frame,
        mode: mode,
      );
    });

    testWidgets('capture company$suffix', skip: !shotsEnabled, (t) async {
      await captureScreen(t, 'bz-130$suffix', pushed(CompanyScreen(loader: (_) async => _company, onEdit: (_) async => false)), logical: _frame, mode: mode);
    });

    testWidgets('capture company edit$suffix', skip: !shotsEnabled, (t) async {
      final api = OnboardingApi(
        baseUrl: 'https://onboarding.test',
        send: (build) async => http.Response.bytes(
          utf8.encode('{"cities":[{"slug":"almaty","nameRu":"Алматы"}],"sectors":[]}'),
          200,
        ),
      );
      await captureScreen(
        t,
        'bz-131$suffix',
        pushed(CompanyEditScreen(
          api: api,
          initial: const CompanyProfile(tradeName: 'Мастер Дом', sector: 'Ремонт дома', description: 'Сантехника и электрика', phone: '+7 700 123 45 67', whatsapp: '+7 700 123 45 67', address: 'ул. Абая, 24', citySlug: 'almaty', hasLogo: true),
        )),
        logical: _frame,
        mode: mode,
      );
    });

    for (final (name, status) in [('bz-112', 'processing'), ('bz-112-received', 'succeeded')]) {
      testWidgets('capture $name$suffix', skip: !shotsEnabled, (t) async {
        await captureScreen(t, '$name$suffix', pushed(PaymentsScreen(api: PaymentsServer(status: status, amount: 9500).api)), logical: _frame, mode: mode);
      });
    }

    for (final (name, open) in <(String, Future<Object?> Function(BuildContext))>[
      ('bz-113', (c) => showConfirmReceiptSheet(c, orderNumber: 'Z-100042', amountTenge: 9500, methods: const ['kaspi_qr', 'cash', 'remote'], selected: 'kaspi_qr')),
      ('bz-114', showRejectClaimSheet),
      ('bz-115', (c) => showRecordReturnSheet(c, maxTenge: 9500, methods: const ['cash', 'kaspi_qr'])),
      ('bz-117', (c) => showPaymentPeriodSheet(c, initial: DateTimeRange(start: DateTime(2026, 12), end: DateTime(2026, 12, 30)))),
    ]) {
      testWidgets('capture $name$suffix', skip: !shotsEnabled, (t) async {
        await captureScreen(
          t,
          '$name$suffix',
          Scaffold(body: Builder(builder: (c) => TextButton(onPressed: () => open(c), child: const Text('open')))),
          logical: _frame,
          mode: mode,
          settle: (t) async {
            await t.tap(find.text('open'));
            await t.pumpAndSettle();
          },
        );
      });
    }

    testWidgets('capture payment settings$suffix', skip: !shotsEnabled, (t) async {
      await captureScreen(t, 'bz-116$suffix', pushed(PaymentSettingsScreen(api: PaymentsServer().api)), logical: _frame, mode: mode);
    });

    testWidgets('capture disputes$suffix', skip: !shotsEnabled, (t) async {
      PartnerDisputeItem item(String id, String number, String title, DisputeStatus status, int day) =>
          PartnerDisputeItem(id: id, bookingId: 'o1', orderNumber: number, serviceTitle: title, reason: 'quality', description: 'x', status: status, createdAt: DateTime(2026, 12, day));
      final api = _HubApi()
        ..disputeListData = [item('d1', 'Z-100028', 'Уборка квартиры', DisputeStatus.open, 29), item('d2', 'Z-100009', 'Монтаж люстры', DisputeStatus.resolved, 12)];
      await captureScreen(t, 'bz-118$suffix', pushed(DisputesScreen(api: api)), logical: _frame, mode: mode);
    });

    for (final (name, status) in [('bz-119', DisputeStatus.open), ('bz-120', DisputeStatus.resolved)]) {
      testWidgets('capture $name$suffix', skip: !shotsEnabled, (t) async {
        final now = DateTime(2026, 12, 29, 12);
        final api = _HubApi()
          ..disputeThreads['o1:d1'] = [
            ThreadMessage(id: 'm1', authorRole: 'consumer', body: 'Окна остались грязными.', photos: const [], createdAt: now),
            ThreadMessage(id: 'm2', authorRole: 'business', body: 'Мастер приедет переделать 31 декабря.', photos: const [], createdAt: now),
          ];
        await captureScreen(
          t,
          '$name$suffix',
          pushed(DisputeDetailScreen(
            api: api,
            bookingId: 'o1',
            disputeId: 'd1',
            orderNumber: 'Z-100028',
            serviceTitle: 'Уборка квартиры',
            priceLabel: '18 000 ₸',
            reason: 'quality',
            description: 'Окна остались грязными после уборки',
            status: status,
            resolution: status == DisputeStatus.resolved ? 'Исправлено по гарантии' : null,
            createdAt: now,
          )),
          logical: _frame,
          mode: mode,
        );
      });
    }

    testWidgets('capture reviews$suffix', skip: !shotsEnabled, (t) async {
      final orders = [
        for (final (id, service, name) in [('r1', 'Замена смесителя', 'Алия Н.'), ('r2', 'Ремонт проводки', 'Марат Т.'), ('r3', 'Уборка квартиры', 'Динара С.')])
          namedOrder(OrderStatus.completed, id, service, customerName: name),
      ];
      final api = FakeApi(orders)
        ..feedbackById['r1'] = OrderFeedback(review: OrderReview(rating: 5, comment: 'Всё аккуратно.', createdAt: DateTime(2026, 12, 29)))
        ..feedbackById['r2'] = OrderFeedback(review: OrderReview(rating: 5, comment: 'Быстро нашли причину.', createdAt: DateTime(2026, 12, 28)))
        ..feedbackById['r3'] = OrderFeedback(review: OrderReview(rating: 3, comment: 'Окна пришлось переделывать.', createdAt: DateTime(2026, 12, 27)));
      await captureScreen(t, 'bz-121$suffix', pushed(ReviewsScreen(api: api)), logical: _frame, mode: mode);
    });

    testWidgets('capture settings$suffix', skip: !shotsEnabled, (t) async {
      await captureScreen(t, 'bz-132$suffix', pushed(AppSettingsScreen(settings: AppSettings(), onSignOut: () {})), logical: _frame, mode: mode);
    });
  }
}
