import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/booking/models.dart';
import 'package:zangar_client/home/home_api.dart';
import 'package:zangar_client/home/home_models.dart';
import 'package:zangar_client/service_details/details_models.dart';
import 'package:zangar_client/search/search_api.dart';
import 'package:zangar_client/search/search_models.dart';
import 'package:zangar_client/catalog/catalog_repository.dart' show CatalogServicePage;

import 'booking_test.dart' show FakeBackend, pause, signedIn;
import 'search_test.dart' show FakeSearchApi;
import 'support/shot.dart';

/// Opt-in captures of the V3.1 Home, Services, search and details screens (see support/shot.dart). TEST data only.
class _Backend extends FakeBackend implements SearchApi, HomeBrowseApi {
  _Backend() : super(services: const [ServiceOffer(id: 'faucet', title: 'Замена смесителя', summary: 'Демонтаж и установка', priceFromTenge: 8000, masterName: 'Ерлан')]);
  @override
  Future<HomeSectionPage> section(String key, {required String lang, String? city, int page = 0, List<String> recent = const []}) async => HomeSectionPage(items: _data.popular, hasMore: false);
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
  final search = FakeSearchApi();
  @override
  Future<CatalogServicePage> searchServices({required String lang, String? city, required String query, required String sort, required int page, int size = 20, int? minPrice, int? maxPrice, double? minRating}) =>
      search.searchServices(lang: lang, city: city, query: query, sort: sort, page: page);
  @override
  Future<MasterPage> searchMasters({required String lang, String? city, required String query, required int page, int size = 20}) => search.searchMasters(lang: lang, query: query, page: page);
  @override
  Future<CompanyPage> searchCompanies({String? city, required String query, required int page, int size = 20}) => search.searchCompanies(query: query, page: page);
  @override
  Future<void> setFavorite(String serviceId, bool favorite) => search.setFavorite(serviceId, favorite);
}

HomeCard _card(String id, String title, int price) => HomeCard(id: id, title: title, priceFromTenge: price, favorite: false);

final _data = HomeData(
  city: const HomeCity(slug: 'almaty', name: 'Алматы'),
  unread: 1,
  categories: const [
    HomeCategory(id: 'c1', title: 'Сантехника', icon: 'plumbing'),
    HomeCategory(id: 'c2', title: 'Электрика', icon: 'electrical'),
    HomeCategory(id: 'c4', title: 'Уборка', icon: 'cleaning'),
    HomeCategory(id: 'c7', title: 'Климат', icon: 'climate'),
    HomeCategory(id: 'c3', title: 'Ремонт', icon: 'repair'),
    HomeCategory(id: 'c5', title: 'Сборка мебели', icon: 'furniture'),
    HomeCategory(id: 'c6', title: 'Бытовая техника', icon: 'other'),
  ],
  popular: [_card('faucet', 'Замена смесителя', 8000), _card('ac', 'Чистка кондиционера', 9000)],
  masters: const [HomeMaster(master: CatalogMaster(id: 'm1', name: 'Ерлан Садыков', specialty: 'Сантехник', verified: true, rating: 4.9, reviewCount: 38))],
  seasonal: [_card('ac2', 'Чистка кондиционера', 9000)],
  offers: const [HomeOffer(id: 'o', serviceId: 's', serviceTitle: 'Замена розетки', percent: 20, priceFromTenge: 4000, originalPriceTenge: 5000)],
  repeats: [HomeRepeat(orderId: 'r', serviceId: 'faucet', title: 'Замена смесителя', orderedAt: DateTime(2026, 11, 12), categoryIcon: 'plumbing')],
);

const _details = ServiceDetails(
  id: 'faucet',
  title: 'Замена смесителя',
  description: '',
  citySlug: 'almaty',
  gallery: [],
  rating: 4.9,
  reviewCount: 38,
  price: ServicePrice(type: PriceType.from, amount: 8000, currency: 'KZT'),
  benefits: [ServiceBenefit(BenefitType.warranty, months: 3), ServiceBenefit(BenefitType.flexibleTime)],
  included: [IncludedWork(id: '1', title: 'Демонтаж старого смесителя'), IncludedWork(id: '2', title: 'Установка и подключение нового'), IncludedWork(id: '3', title: 'Проверка на протечки')],
  master: RecommendedMaster(id: 'm1', name: 'Ерлан Садыков', specialty: 'Сантехник', experienceYears: 7, rating: 4.9, reviewCount: 38, verified: true, available: true),
  favorite: false,
  orderAvailable: true,
);

void main() {
  testWidgets('captures: home, services, search, details', skip: !shotsEnabled, (t) async {
    await loadShotFonts();
    final key = GlobalKey();
    final b = _Backend()
      ..homeData = _data
      ..detailsOverride = _details;
    await signedIn(t, b, openServices: false, size: const Size(390, 844), wrap: (c) => RepaintBoundary(key: key, child: c));
    phoneChrome(t);
    await pause(t);
    await shotOf(t, key, 'home');
    await t.drag(find.byKey(const Key('super-home')), const Offset(0, -640));
    await pause(t);
    await shotOf(t, key, 'home-scrolled');
    await t.drag(find.byKey(const Key('super-home')), const Offset(0, 4000));
    await pause(t);
    await t.tap(find.byKey(const Key('tab-catalog')));
    await pause(t);
    await shotOf(t, key, 'services');
    await t.tap(find.byKey(const Key('tab-home')));
    await pause(t);
    await t.tap(find.byKey(const Key('home-filters')));
    await pause(t);
    await t.tapAt(const Offset(10, 10));
    await pause(t);
    await shotOf(t, key, 'search');
    await t.enterText(find.byKey(const Key('search-input')), 'аквариум');
    await pause(t);
    await shotOf(t, key, 'search-empty');
    Navigator.of(t.element(find.byKey(const Key('search-screen')))).pop();
    await pause(t);
    await t.tap(find.byKey(const Key('home-search')));
    await pause(t);
    FocusManager.instance.primaryFocus?.unfocus();
    await pause(t);
    await shotOf(t, key, 'catalog');
    await t.tap(find.byKey(const Key('tab-home')));
    await pause(t);
    for (final (finder, name) in [(find.byKey(const Key('all-popular')), 'section'), (find.byKey(const Key('popular-faucet')), 'details')]) {
      await t.scrollUntilVisible(finder, 150, scrollable: find.byType(Scrollable).first);
      await t.ensureVisible(finder);
      await t.pump();
      await t.tap(finder);
      await pause(t);
      await shotOf(t, key, name);
      Navigator.of(t.element(find.byType(Scaffold).last)).pop();
      await pause(t);
    }
  });
}
