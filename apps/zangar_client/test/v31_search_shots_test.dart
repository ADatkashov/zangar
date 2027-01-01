// Opt-in V3.1 captures of search (127:103001), security (127:104502) and cancelled orders (127:104130); see
// support/shot.dart. TEST data only; skipped in the normal run.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/booking/models.dart';
import 'package:zangar_client/catalog/catalog_repository.dart' show CatalogService, CatalogServicePage;
import 'package:zangar_client/home/home_models.dart';
import 'package:zangar_client/search/search_api.dart';
import 'package:zangar_client/search/search_models.dart';
import 'package:zangar_client/security/security_api.dart';
import 'package:zangar_client/security/security_screen.dart';
import 'package:zangar_client/shell/user_profile.dart';

import 'booking_test.dart' show FakeBackend, pause, signedIn;
import 'orders_fakes.dart';
import 'orders_test.dart' show tapKey;
import 'security_test.dart' show FakeSecurityApi;
import 'support/fake_account.dart';
import 'support/shot.dart';

class _Backend extends FakeBackend implements SearchApi {
  _Backend() : super(services: const []) {
    homeData = const HomeData(city: HomeCity(slug: 'almaty', name: 'Алматы'), unread: 0, categories: [HomeCategory(id: 'c1', title: 'Сантехника', icon: 'plumbing')]);
  }
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
  static const _items = [
    CatalogService(id: 'a', title: 'Замена смесителя', description: 'Снимем старый и поставим новый', categoryId: 'c1', priceFromTenge: 8000),
    CatalogService(id: 'b', title: 'Установка раковины', description: 'Монтаж', categoryId: 'c1', priceFromTenge: 0, priceType: 'after_diagnostics'),
    CatalogService(id: 'c', title: 'Устранение протечки', description: 'Найдём и устраним', categoryId: 'c1', priceFromTenge: 0, priceType: 'negotiable'),
  ];
  @override
  Future<CatalogServicePage> searchServices({required String lang, String? city, required String query, required String sort, required int page, int size = 20, int? minPrice, int? maxPrice, double? minRating}) async =>
      const CatalogServicePage(city: 'almaty', total: 3, items: _items, hasMore: false);
  @override
  Future<MasterPage> searchMasters({required String lang, String? city, required String query, required int page, int size = 20}) async => const MasterPage(city: 'almaty', total: 0, items: [], hasMore: false);
  @override
  Future<CompanyPage> searchCompanies({String? city, required String query, required int page, int size = 20}) async => const CompanyPage(city: 'almaty', total: 0, items: [], hasMore: false);
}

class _Name implements ProfileApi {
  @override
  Future<ProfileName> getName() async => (displayName: 'Алия', surname: 'Нурланова');
  @override
  Future<ProfileName> putName(String displayName, String? surname) async => (displayName: displayName, surname: surname);
}

void main() {
  const size = Size(390, 844);

  testWidgets('captures: search and security', skip: !shotsEnabled, (t) async {
    await loadShotFonts();
    final key = GlobalKey();
    final profile = UserProfile(remote: _Name(), account: FakeAccount());
    await signedIn(t, _Backend(), openServices: false, size: size, profile: profile, wrap: (c) => RepaintBoundary(key: key, child: c));
    phoneChrome(t);
    await pause(t);
    await t.tap(find.byKey(const Key('tab-catalog')));
    await pause(t);
    await t.tap(find.byKey(const Key('tab-home')));
    await pause(t);
    await t.tap(find.byKey(const Key('home-filters')));
    await pause(t);
    await t.tapAt(const Offset(10, 10));
    await pause(t);
    await t.enterText(find.byKey(const Key('search-input')), 'смеситель');
    await pause(t);
    FocusManager.instance.primaryFocus?.unfocus();
    await pause(t);
    await shotOf(t, key, 'search');
    final nav = Navigator.of(t.element(find.byKey(const Key('search-screen'))));
    nav.pop();
    await pause(t);

    await t.tap(find.byKey(const Key('tab-profile')));
    await pause(t);
    final security = FakeSecurityApi()
      ..credentialList = const [SecurityCredential(id: 'k', type: 'webauthn-passwordless', label: 'iPhone')]
      ..sessionList = [
        SecuritySession(id: 's2', ipAddress: '5.6.7.8', clients: const ['zangar-client'], current: false, startedAt: DateTime(2026, 12, 20, 9), lastAccessAt: DateTime(2026, 12, 28, 9)),
        SecuritySession(id: 's1', ipAddress: '1.2.3.4', clients: const ['zangar-client'], current: true, startedAt: DateTime(2026, 12, 30, 9), lastAccessAt: DateTime(2026, 12, 30, 10)),
      ];
    nav.push(MaterialPageRoute<void>(builder: (_) => SecurityScreen(api: security)));
    await pause(t);
    await shotOf(t, key, 'security');
  });

  testWidgets('captures: cancelled orders', skip: !shotsEnabled, (t) async {
    await loadShotFonts();
    phoneChrome(t);
    final key = GlobalKey();
    final orders = FakeOrdersApi([
      FakeOrder('x1', number: 'Z-100009', status: BookingStatus.cancelled, cancelReason: 'Изменились планы, уезжаю из города на две недели, поэтому перенесу заказ на следующий месяц, когда вернусь домой', events: ['create', 'cancel'], title: 'Чистка кондиционера'),
      FakeOrder('x2', number: 'Z-100010', status: BookingStatus.declined, events: ['create', 'decline'], title: 'Замена смесителя'),
    ]);
    await signedIn(t, FakeBackend(), openServices: false, size: size, orders: orders, wrap: (c) => RepaintBoundary(key: key, child: c));
    await t.tap(find.byKey(const Key('tab-requests')));
    await pause(t);
    await tapKey(t, 'orders-tab-cancelled');
    await shotOf(t, key, 'orders-cancelled');
  });
}
