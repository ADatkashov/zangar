import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/applications/applications_api.dart';
import 'package:zangar_control/reviews/reviews_api.dart';
import 'package:zangar_control/shell/app_settings.dart';
import 'package:zangar_control/shell/control_backends.dart';
import 'package:zangar_control/shell/control_shell.dart';

import 'catalog_test.dart' show FakeAccountSecurity, FakeCatalog;
import 'onboarding_test.dart' show FakePartners;
import 'reviews_test.dart' show FakeReviews;
import 'support/admin_fakes.dart';
import 'support/notice_fakes.dart';
import 'support/shot.dart';
import 'support_test.dart' show FakeSupport;
import 'ui_test.dart' show FakeApi, dispute;
import 'wiring_screens_test.dart' show FakeInsights, FakeRequests;

/// Captures of the moderation and review screens at the V3.1 frame size and on a phone (synthetic data).
const _desk = Size(1440, 900);
const _phone = Size(390, 844);

Map<String, Object?> _application(String id, String form, String name, String status, String submitted) => {
  'id': id,
  'submissionId': 's-$id',
  'status': status,
  'submittedAt': submitted,
  'hasLogo': true,
  'company': {'legalForm': form, 'registrationNumber': '000000000000', 'officialName': name, 'sector': 'home-services'},
  'profile': {'tradeName': name, 'city': 'almaty', 'address': 'ул. Сатпаева, 90', 'phone': '+77000000000'},
  'representative': {'firstName': 'Нурлан', 'lastName': 'Ахметов', 'position': 'директор', 'email': 'info@example.kz'},
};

ApplicationsApi _applications() {
  final list = [
    _application('a1', 'LLP', 'АкваМастер', 'UNDER_REVIEW', '2026-12-27T09:15:00Z'),
    _application('a2', 'SOLE_TRADER', 'ИП Сейтқали', 'SUBMITTED', '2026-12-29T11:00:00Z'),
  ];
  return ApplicationsApi(
    baseUrl: 'http://x',
    send: (build) async {
      final path = (build() as http.Request).url.path;
      final Object body = path.endsWith('/history')
          ? [
              {'status': 'DRAFT', 'occurredAt': '2026-12-26T11:02:00Z'},
              {'status': 'SUBMITTED', 'occurredAt': '2026-12-27T09:15:00Z'},
              {'status': 'UNDER_REVIEW', 'occurredAt': '2026-12-30T09:40:00Z'},
            ]
          : path.endsWith('business-applications')
          ? list
          : list.first;
      return http.Response.bytes(utf8.encode(jsonEncode(body)), 200);
    },
  );
}

ControlReview _review(String n, int rating, String title, String company, String created, {bool published = false}) =>
    ControlReview(
      id: 'r$n', bookingId: 'o2', orderNumber: 'Z-$n', serviceTitle: title, partnerName: company, rating: rating,
      comment: 'Приехали вовремя, но кухню убрали наполовину: духовку и фартук не тронули, пришлось доделывать самим.',
      punctual: true, quality: false, tidy: false, published: published, createdAt: created,
    );

Widget _app() {
  final access = makeAccess();
  final settings = AppSettings();
  access.load();
  return ControlBackends(
    specialistRequests: FakeRequests(),
    reviewInsights: FakeInsights(),
    child: ListenableBuilder(
      listenable: access,
      builder: (context, _) => ControlShell(
        api: FakeApi([dispute()]),
        partners: FakePartners(),
        support: FakeSupport(),
        catalog: FakeCatalog(),
        orders: FakeNoticeOrders(),
        applications: _applications(),
        reviews: FakeReviews()
          ..items = [
            _review('101038', 2, 'Генеральная уборка', 'Чисто Дом', '2026-12-26T10:00:00Z'),
            _review('101040', 5, 'Замена розетки', 'ЭлектроДом', '2026-12-28T10:00:00Z'),
            _review('101047', 4, 'Сборка шкафа', 'МебельСервис', '2026-12-29T10:00:00Z'),
            _review('101050', 1, 'Чистка кондиционера', 'КлиматСервис', '2026-12-30T10:00:00Z'),
          ],
        access: access,
        accountSecurity: FakeAccountSecurity(),
        settings: settings,
        onSignOut: () {},
      ),
    ),
  );
}

Future<void> _tap(WidgetTester t, Finder f) async {
  if (f.evaluate().isEmpty) return;
  await t.ensureVisible(f.first);
  await t.pumpAndSettle();
  await t.tap(f.first);
  await t.pumpAndSettle();
}

Future<void> _open(WidgetTester t, String key) async {
  await t.pumpAndSettle();
  final f = find.byKey(Key(key));
  if (f.evaluate().isEmpty) {
    await _tap(t, find.byKey(const Key('tab-more')));
    if (f.evaluate().isEmpty) {
      await t.scrollUntilVisible(f, 120,
          scrollable: find.descendant(of: find.byKey(const Key('control-sidebar')), matching: find.byType(Scrollable)).first);
    }
  }
  await _tap(t, f);
}

void main() {
  const screens = <String, List<String>>{
    'company': ['tab-moderation'],
    'specialist': ['tab-moderation', 'mod-specialists'],
    'mod-reviews': ['tab-moderation', 'mod-reviews'],
    'reviews': ['tab-reviews'],
    'complaints': ['tab-reviews', 'text:Жалобы'],
    'decision': ['tab-reviews', 'text:Жалобы', 'rc-decide-c1', 'rc-opt-resolved'],
    'analytics': ['tab-reviews', 'text:Аналитика рейтингов'],
  };
  for (final e in screens.entries) {
    for (final (suffix, size, mode) in [
      ('', _desk, ThemeMode.light),
      ('-dark', _desk, ThemeMode.dark),
      ('-phone', _phone, ThemeMode.light),
    ]) {
      testWidgets('capture v31 ${e.key}$suffix', skip: !shotsEnabled, (t) async {
        await captureScreen(t, '${e.key}$suffix', _app(), logical: size, mode: mode, settle: (t) async {
          await t.pumpAndSettle();
          for (final step in e.value) {
            if (step.startsWith('text:')) {
              await _tap(t, find.text(step.substring(5)));
            } else {
              await _open(t, step);
            }
          }
        });
      });
    }
  }
}
