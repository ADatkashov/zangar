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
import 'package:zangar_business/ui/orders_scope.dart';
import 'package:zangar_design/zangar_design.dart' show Feed;

import 'order_fixtures.dart' show FakeApi;
import 'support/payments_server.dart';
import 'support/shot.dart';

/// Captures of the V3.1 company frames (BZ-V3-110 … 134) on their 390x844 canvas.
const _frame = Size(390, 844);

class _HubApi extends FakeApi implements PaymentsProvider {
  _HubApi() : super(const []);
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
          initial: const CompanyProfile(tradeName: 'Мастер Дом', description: 'Сантехника и электрика', phone: '+7 700 123 45 67', whatsapp: '+7 700 123 45 67', address: 'ул. Абая, 24', citySlug: 'almaty'),
        )),
        logical: _frame,
        mode: mode,
      );
    });

    testWidgets('capture settings$suffix', skip: !shotsEnabled, (t) async {
      await captureScreen(t, 'bz-132$suffix', pushed(AppSettingsScreen(settings: AppSettings(), onSignOut: () {})), logical: _frame, mode: mode);
    });
  }
}
