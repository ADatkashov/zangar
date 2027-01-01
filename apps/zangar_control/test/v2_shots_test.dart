import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_design/zangar_design.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/ui/finance_screen.dart';
import 'package:zangar_control/applications/applications_api.dart';
import 'package:zangar_control/reviews/reviews_api.dart' show ControlReview;
import 'package:zangar_control/shell/app_settings.dart';
import 'package:zangar_control/shell/control_backends.dart';
import 'package:zangar_control/shell/control_shell.dart';

import 'ops_screens_test.dart' show FakeFinance;
import 'catalog_test.dart' show FakeAccountSecurity, FakeCatalog;
import 'onboarding_test.dart' show FakePartners;
import 'orders_test.dart' show FakeOrders;
import 'reviews_test.dart' show FakeReviews;
import 'support/admin_fakes.dart';
import 'support/notice_fakes.dart';
import 'support/shot.dart';
import 'support_test.dart' show FakeSupport;
import 'ui_test.dart' show FakeApi, dispute;
import 'wiring_screens_test.dart' show FakePage, FakeRequests;

/// Captures at the content size of the Control Design V2 prototype (desktop app frame and a phone).
const _desk = Size(1193, 862);
const _phone = Size(390, 844);

ControlReview _review(String id, bool published, int rating, String comment) => ControlReview(
  id: id, bookingId: 'o2', orderNumber: 'Z-100501', serviceTitle: 'Электрик', partnerName: 'Мастер ТОО', rating: rating,
  comment: comment, punctual: true, quality: true, tidy: false, published: published, createdAt: '2026-12-14T10:00:00Z',
);

ApplicationsApi _applications() => ApplicationsApi(
  baseUrl: 'http://x',
  send: (request) async => http.Response.bytes(
    utf8.encode(jsonEncode([
      {'id': 'a1', 'status': 'SUBMITTED', 'company': {'officialName': 'ТОО «Дом Мастер»'}},
    ])),
    200,
  ),
);

Widget _app() {
  // The finance section needs its own right, which the shared super admin fixture does not carry.
  final access = makeAccess(admin: FakeAdmin(perms: {...allAdminPerms, 'FINANCE_READ'}));
  final settings = AppSettings();
  access.load();
  return ControlBackends(
    specialistRequests: FakeRequests(),
    ordersPage: FakePage(),
    child: ListenableBuilder(
      listenable: access,
      builder: (context, _) => ControlShell(
        api: FakeApi([dispute()]),
        partners: FakePartners(),
        support: FakeSupport(),
        catalog: FakeCatalog(),
        orders: FakeNoticeOrders()..extra.add(FakeOrders.orderWithPoint),
        applications: _applications(),
        reviews: FakeReviews()..items = [_review('r1', false, 5, 'Качественно и быстро'), _review('r2', true, 4, 'Всё хорошо')],
        access: access,
        accountSecurity: FakeAccountSecurity(),
        settings: settings,
        onSignOut: () {},
      ),
    ),
  );
}

Future<void> _open(WidgetTester t, String key) async {
  await t.pumpAndSettle();
  if (find.byKey(Key(key)).evaluate().isEmpty) {
    if (find.byKey(const Key('tab-more')).evaluate().isNotEmpty) {
      await t.tap(find.byKey(const Key('tab-more')));
      await t.pumpAndSettle();
    }
    if (find.byKey(Key(key)).evaluate().isEmpty) {
      await t.scrollUntilVisible(find.byKey(Key(key)), 120,
          scrollable: find.descendant(of: find.byKey(const Key('control-sidebar')), matching: find.byType(Scrollable)).first);
    }
  }
  await t.ensureVisible(find.byKey(Key(key)));
  await t.pumpAndSettle();
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

void main() {
  const screens = <String, List<String>>{
    'dashboard': [],
    'orders': ['tab-orders'],
    'detail': ['tab-orders', 'order-o1'],
    'moderation': ['tab-moderation'],
    'moderation-specialists': ['tab-moderation', 'mod-specialists'],
    'moderation-reviews': ['tab-moderation', 'mod-reviews'],
    'team': ['tab-specialists'],
    'catalog': ['tab-catalog'],
    'clients': ['tab-clients'],
    'finance': ['tab-finance'],
    'analytics': ['tab-analytics'],
    'reviews': ['tab-reviews'],
    'support': ['tab-disputes-support', 'seg-support'],
    'disputes': ['tab-disputes-support'],
    'notifications': ['tab-notifications'],
    'audit': ['tab-audit'],
    'security': ['tab-security'],
  };
  for (final e in screens.entries) {
    for (final (suffix, size) in [('', _desk), ('-phone', _phone)]) {
      testWidgets('capture v2 ${e.key}$suffix', skip: !shotsEnabled, (t) async {
        await captureScreen(t, '${e.key}$suffix', _app(), logical: size, settle: (t) async {
          await t.pumpAndSettle();
          for (final key in e.value) {
            await _open(t, key);
          }
        });
      });
    }
  }

  // The shell's fake orders have no finance server, so the server-backed payments list is captured on its own.
  for (final (suffix, size) in [('', _desk), ('-phone', _phone)]) {
    testWidgets('capture v2 finance-server$suffix', skip: !shotsEnabled, (t) async {
      await captureScreen(
        t,
        'finance-server$suffix',
        MaterialApp(
          locale: const Locale('ru'),
          supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: zangarLightTheme(),
          home: FinanceScreen(api: FakeOrders(), finance: FakeFinance()..count = 3..mode = 'direct'),
        ),
        logical: size,
        settle: (t) async => t.pumpAndSettle(),
      );
    });
  }
}
