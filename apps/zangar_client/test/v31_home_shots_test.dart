import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/booking/models.dart';
import 'package:zangar_client/home/home_api.dart';
import 'package:zangar_client/home/home_models.dart';
import 'package:zangar_design/zangar_design.dart' show CityTime;
import 'package:zangar_client/service_details/details_models.dart';
import 'package:zangar_client/search/search_api.dart';
import 'package:zangar_client/search/search_models.dart';
import 'package:zangar_client/catalog/catalog_repository.dart';
import 'package:zangar_client/home/home_cards.dart' show debugHomePhotos;

import 'beauty_fakes.dart';
import 'booking_test.dart' show FakeBackend, pause, signedIn;
import 'orders_fakes.dart';
import 'search_test.dart' show FakeSearchApi;
import 'support/shell_steps.dart';
import 'support/shot.dart';

/// Opt-in captures of the V3.1 Home, Services, search and details screens (see support/shot.dart). TEST data only.
class _Backend extends FakeBackend implements SearchApi, HomeBrowseApi {
  _Backend() : super(services: const [ServiceOffer(id: 'faucet', title: 'Замена смесителя', summary: 'Демонтаж и установка', priceFromTenge: 8000, masterName: 'Ерлан')]);
  @override
  Future<HomeSectionPage> section(String key, {required String lang, String? city, int page = 0, List<String> recent = const []}) async => HomeSectionPage(items: _data.popular, hasMore: false);
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
  final search = FakeSearchApi();

  /// Off before the catalog captures: that screen loads pictures over the network, which tests do not have.
  bool catalogPhotos = true;

  /// Stand-in pictures of the category list, read by this test only.
  @override
  Future<CatalogPage> categoryPage({required String language, String? city, required String query, String? category, required int page}) async => CatalogPage(
        city: 'almaty',
        filters: const [],
        items: [for (final c in _data.categories) CatalogCategory(id: c.id, title: c.title, description: '', icon: c.icon, imageUrl: catalogPhotos && _seed != null ? c.icon : null, reviewCount: 0)],
        hasMore: false,
      );
  @override
  Future<CatalogServicePage> searchServices({required String lang, String? city, required String query, required String sort, required int page, int size = 20, int? minPrice, int? maxPrice, double? minRating}) =>
      search.searchServices(lang: lang, city: city, query: query, sort: sort, page: page);
  @override
  Future<MasterPage> searchMasters({required String lang, String? city, required String query, required int page, int size = 20}) => search.searchMasters(lang: lang, query: query, page: page);
  @override
  Future<CompanyPage> searchCompanies({String? city, required String query, required int page, int size = 20}) => search.searchCompanies(query: query, page: page);
}

HomeCard _card(String id, String title, int price) => HomeCard(id: id, title: title, priceFromTenge: price, favorite: false);

final _data = HomeData(
  city: const HomeCity(slug: 'almaty', name: 'Алматы'),
  unread: 1,
  categories: const [
    HomeCategory(id: 'c1', title: 'Сантехника', icon: 'plumbing'),
    HomeCategory(id: 'c2', title: 'Электрика', icon: 'electrical'),
    HomeCategory(id: 'c4', title: 'Уборка', icon: 'cleaning'),
    HomeCategory(id: 'c7', title: 'Климат (кондиционеры)', icon: 'climate'),
    HomeCategory(id: 'c3', title: 'Ремонт', icon: 'repair'),
    HomeCategory(id: 'c5', title: 'Сборка мебели', icon: 'furniture'),
    HomeCategory(id: 'c6', title: 'Бытовая техника', icon: 'appliances'),
  ],
  popular: [_card('faucet', 'Замена смесителя', 8000), _card('ac', 'Чистка кондиционера', 9000)],
  masters: const [
    HomeMaster(master: CatalogMaster(id: 'm1', name: 'Ерлан Садыков', specialty: 'Сантехник', verified: true, rating: 4.9, reviewCount: 38)),
    HomeMaster(master: CatalogMaster(id: 'm2', name: 'Марат Ибраев', specialty: 'Электрик', verified: true, reviewCount: 0)),
  ],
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

/// A folder of `category-<icon>.jpg` stand-ins for the pictures the server would send; without it glyphs are captured.
final _seed = Platform.environment['ZANGAR_PHOTOS'];

Future<void> _stubPictures(WidgetTester t) async {
  final seed = _seed;
  if (seed == null) return;
  debugHomePhotos = (url) => FileImage(File('$seed/category-$url.jpg'));
  addTearDown(() => debugHomePhotos = null);
  await t.runAsync(() async {
    for (final c in _data.categories) {
      final done = Completer<void>();
      FileImage(File('$seed/category-${c.icon}.jpg')).resolve(ImageConfiguration.empty).addListener(ImageStreamListener((_, _) => done.isCompleted ? null : done.complete()));
      await done.future;
    }
  });
}

/// Both directions switched on, with the Home data and category pictures above.
class _TwoDirections extends BeautyEnabledBackend {
  _TwoDirections() {
    homeData = _data;
  }
  @override
  Future<CatalogPage> categoryPage({required String language, String? city, required String query, String? category, required int page}) =>
      _Backend().categoryPage(language: language, query: query, page: page);
}

Future<void> _directionArt(WidgetTester t) async {
  final context = t.element(find.byType(MaterialApp).first);
  await t.runAsync(() async {
    for (final n in ['home', 'beauty']) {
      await precacheImage(AssetImage('assets/directions/$n.jpg'), context);
    }
  });
  await t.pump();
}

void main() {
  for (final (name, both) in [('home-two-directions', true), ('home-active-order', false)]) {
    testWidgets('captures: $name', skip: !shotsEnabled, (t) async {
      await loadShotFonts();
      await _stubPictures(t);
      final key = GlobalKey();
      final today = CityTime.now();
      final order = FakeOrder('o1', number: 'Z-1', status: BookingStatus.enRoute, title: 'Замена смесителя', slot: DateTime(today.year, today.month, today.day, 14));
      await signedIn(t, both ? _TwoDirections() : (_Backend()..homeData = _data),
          openServices: false,
          size: const Size(390, 844),
          wrap: (c) => RepaintBoundary(key: key, child: c),
          modules: [if (both) FakeBeauty().module()],
          orders: FakeOrdersApi(both ? [] : [order]));
      phoneChrome(t);
      await pause(t);
      await _directionArt(t);
      await shotOf(t, key, name);
      if (both) {
        await t.tap(find.byKey(const Key('tab-catalog')));
        await pause(t);
        await _directionArt(t);
        await shotOf(t, key, 'services-two-directions');
      }
    });
  }

  testWidgets('captures: home, services, search, details', skip: !shotsEnabled, (t) async {
    await loadShotFonts();
    await _stubPictures(t);
    final key = GlobalKey();
    final b = _Backend()
      ..homeData = _data
      ..detailsOverride = _details;
    await signedIn(t, b, openServices: false, size: const Size(390, 844), wrap: (c) => RepaintBoundary(key: key, child: c));
    phoneChrome(t);
    await pause(t);
    await shotOf(t, key, 'home');
    await t.drag(find.byKey(const Key('super-home')), const Offset(0, -705));
    await pause(t);
    await shotOf(t, key, 'home-scrolled');
    await t.drag(find.byKey(const Key('super-home')), const Offset(0, 4000));
    await pause(t);
    await t.tap(find.byKey(const Key('tab-catalog')));
    await pause(t);
    await _directionArt(t);
    await shotOf(t, key, 'services');
    b.catalogPhotos = false;
    await t.tap(find.byKey(const Key('tab-home')));
    await pause(t);
    await tapOnHome(t, 'all-masters');
    await pause(t);
    await t.tap(find.text('Услуги').last);
    await pause(t);
    await shotOf(t, key, 'search');
    await t.enterText(find.byKey(const Key('search-input')), 'аквариум');
    await pause(t);
    await shotOf(t, key, 'search-empty');
    Navigator.of(t.element(find.byKey(const Key('search-screen')))).pop();
    await pause(t);
    await t.drag(find.byKey(const Key('super-home')), const Offset(0, 4000));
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
      await _directionArt(t);
      await shotOf(t, key, name);
      Navigator.of(t.element(find.byType(Scaffold).last)).pop();
      await pause(t);
    }
  });
}
