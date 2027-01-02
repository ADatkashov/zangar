import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/admin/access_scope.dart';
import 'package:zangar_control/catalog/catalog_api.dart';
import 'package:zangar_control/clients/client_directory_api.dart';
import 'package:zangar_control/partners/partners_api.dart';
import 'package:zangar_control/partners/performance.dart';
import 'package:zangar_control/shell/app_settings.dart';
import 'package:zangar_control/shell/control_shell.dart';

import 'catalog_test.dart' show FakeCatalog;
import 'onboarding_test.dart' show FakePartners;
import 'support/admin_fakes.dart';
import 'support/shot.dart';
import 'support_test.dart' show FakeSupport;
import 'ui_test.dart' show FakeApi;

/// V3.1 captures of clients and companies (Figma 127:246337 … 127:249091), with synthetic data.
const _desk = Size(1440, 900);
const _phone = Size(390, 844);

class _Catalog extends FakeCatalog {
  @override
  Future<List<ClientRow>> clients() async {
    final now = DateTime.now();
    const names = ['Алия Н.', 'Марат Т.', 'Дана М.', '', 'Ерболат Н.', 'Жанна С.', 'Тимур Б.'];
    const orders = [12, 5, 8, 1, 3, 2, 21];
    return [
      for (var i = 0; i < names.length; i++)
        ClientRow(
          subject: i == 0 ? 'u1' : 'c04a5d3e-000$i',
          displayName: names[i].isEmpty ? null : names[i],
          orders: orders[i],
          firstOrderAt: now.subtract(Duration(days: 3 + i * 37)),
          lastOrderAt: now.subtract(Duration(days: i == 5 ? 45 : i)),
        ),
    ];
  }
}

class _Directory extends FakeDirectory {
  @override
  Future<DirectoryPage<ClientOrder>> orders(String subject, {int limit = 20, int offset = 0}) async => (
    total: 3,
    items: [
      for (final (n, service, partner, status, price) in [
        ('Z-100042', 'Замена смесителя', 'СанТехПро', 'pending', 9500),
        ('Z-101062', 'Мелкий ремонт', 'Дом Мастер', 'completed', 12000),
        ('Z-100998', 'Розетки', 'ЭлектроДом', 'cancelled', 6000),
      ])
        (
          id: n,
          orderNumber: n,
          status: status,
          serviceTitle: service,
          partnerName: partner,
          slotStart: DateTime.utc(2026, 12, 30, 9),
          createdAt: DateTime.utc(2026, 12, 28, 9),
          priceType: 'fixed',
          priceFrom: price,
          currency: 'KZT',
          city: 'almaty',
        ),
    ],
  );
}

class _Partners extends FakePartners implements PerformanceApi {
  _Partners() {
    partnerItems = [
      for (final (i, (name, city, services, orders, team)) in [
        ('СанТехПро', 'Алматы', 12, 184, 6),
        ('Чисто Дом', 'Алматы', 8, 241, 11),
        ('ЭлектроДом', 'Астана', 9, 97, 4),
        ('МебельСервис', 'Алматы', 5, 63, 3),
        ('АкваМастер', 'Алматы', 0, 0, 0),
      ].indexed)
        Partner(id: 'p${i + 1}', name: name, city: city, phone: '+7 700 000 00 0$i', servicesCount: services, ordersCount: orders, specialistsCount: team, createdAt: DateTime(2026, 3 + i, 12)),
    ];
    specialistItems = const [
      Specialist(id: 's1', name: 'Ерлан С.', linked: true, verified: true),
      Specialist(id: 's2', name: 'Нурлан Б.', linked: false),
    ];
  }

  @override
  Future<PerformanceReport> performance({required String id, required bool specialist}) async => const PerformanceReport(
    orders: 190,
    completed: 176,
    reviews: 43,
    rating: 4.6,
    orders30: 48,
    completed30: 43,
    cancelled30: 3,
    punctual: 18,
    quality: 24,
    tidy: 12,
    stars: [0, 1, 2, 9, 31],
    months: [
      (month: '2026-07', completed: 21, reviews: 4, rating: 4.4),
      (month: '2026-08', completed: 28, reviews: 6, rating: 4.5),
      (month: '2026-09', completed: 25, reviews: 5, rating: 4.5),
      (month: '2026-10', completed: 34, reviews: 8, rating: 4.6),
      (month: '2026-11', completed: 39, reviews: 9, rating: 4.7),
      (month: '2026-12', completed: 43, reviews: 11, rating: 4.6),
    ],
  );
}

Widget _app(FakeDirectory directory) {
  final access = makeAccess(directory: directory);
  final settings = AppSettings();
  access.load();
  return AccessScope(
    access: access,
    child: ListenableBuilder(
      listenable: access,
      builder: (context, _) => ControlShell(
        api: FakeApi([]),
        partners: _Partners(),
        support: FakeSupport(),
        catalog: _Catalog(),
        access: access,
        settings: settings,
        onSignOut: () {},
      ),
    ),
  );
}

/// Taps the key when the screen has it (some steps exist only after the port).
Future<void> _tap(WidgetTester t, String key) async {
  if (find.byKey(Key(key)).evaluate().isEmpty && key.startsWith('tab-')) {
    if (find.byKey(const Key('tab-more')).evaluate().isNotEmpty) {
      await t.tap(find.byKey(const Key('tab-more')));
      await t.pumpAndSettle();
    }
  }
  final f = find.byKey(Key(key));
  if (f.evaluate().isEmpty) return;
  await t.ensureVisible(f.first);
  await t.pumpAndSettle();
  await t.tap(f.first);
  await t.pumpAndSettle();
}

void main() {
  const card = ['tab-clients', 'client-u1', 'panel-tab-overview'];
  const screens = <String, List<String>>{
    'clients': ['tab-clients'],
    'clients-selected': ['tab-clients', 'client-u1'],
    'card-overview': card,
    'card-orders': [...card, 'card-tab-orders'],
    'card-addresses': [...card, 'card-tab-addresses'],
    'card-reviews': [...card, 'card-tab-reviews'],
    'card-disputes': [...card, 'card-tab-disputes'],
    'block-dialog': [...card, 'client-block'],
    'companies': ['tab-moderation-none', 'tab-business'],
    'companies-selected': ['tab-business', 'company-p1'],
    'specialists': ['tab-business', 'biz-seg-specialists'],
    'specialists-selected': ['tab-business', 'biz-seg-specialists', 'biz-specialist-sp1'],
    'companies-specialists': ['tab-business', 'biz-seg-specialists', 'biz-specialist-sp1'],
    'company-card': ['tab-business', 'company-p1', 'biz-open-card'],
    'specialist-profile': ['tab-business', 'biz-seg-specialists', 'biz-specialist-sp1', 'specialist-open'],
  };
  for (final e in screens.entries) {
    for (final (suffix, size, mode) in [('', _desk, ThemeMode.light), ('-phone', _phone, ThemeMode.light), ('-dark', _desk, ThemeMode.dark)]) {
      if (mode == ThemeMode.dark && e.key != 'clients-selected' && e.key != 'company-card') continue;
      testWidgets('capture v31 ${e.key}$suffix', skip: !shotsEnabled, (t) async {
        await captureScreen(t, '${e.key}$suffix', _app(_Directory()), logical: size, mode: mode, settle: (t) async {
          await t.pumpAndSettle();
          for (final key in e.value) {
            await _tap(t, key);
          }
        });
      });
    }
  }
}
