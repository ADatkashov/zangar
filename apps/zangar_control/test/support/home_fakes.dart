import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/catalog/catalog_api.dart';
import 'package:zangar_control/home/home_api.dart';
import 'package:zangar_control/home/home_models.dart';
import 'package:zangar_control/home/home_offers.dart';
import 'package:zangar_control/ui/home/home_management_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import '../catalog_test.dart' show FakeCatalog;
import '../marketing_test.dart' show FakeBanners;

class HomeCatalog extends FakeCatalog {
  Object? citiesError;

  @override
  Future<List<CityAdminRow>> adminCities() async {
    if (citiesError != null) throw citiesError!;
    return const [
      CityAdminRow(slug: 'almaty', nameRu: 'Алматы', nameKk: 'Алматы', nameEn: 'Almaty'),
      CityAdminRow(slug: 'astana', nameRu: 'Астана', nameKk: 'Астана', nameEn: 'Astana'),
    ];
  }

  @override
  Future<List<CatalogService>> services() async => const [
    CatalogService(id: 's1', title: 'Чистка кондиционера', partnerName: 'ИП Мастер', city: 'almaty', priceFrom: 8000, active: true),
    CatalogService(id: 's2', title: 'Мойка окон', partnerName: 'ТОО Чисто', city: 'almaty', priceFrom: 5000, active: false),
    CatalogService(id: 's3', title: 'Уборка квартиры', partnerName: 'ТОО Чисто', city: 'astana', priceFrom: 12000, active: true),
  ];
}

HomeLayout layoutOf(String? city, {bool overridden = false, List<HomeBlock>? blocks}) => HomeLayout(
  city: city,
  overridden: overridden,
  blocks: blocks ?? [for (final k in homeSectionKeys) HomeBlock(key: k, enabled: true, limit: 6)],
);

HomeCollection sampleCollection() => HomeCollection(
  id: 'c1',
  section: 'seasonal',
  city: 'almaty',
  titleRu: 'К лету',
  titleKk: 'Жазға',
  titleEn: 'For summer',
  startsAt: DateTime.utc(2026, 6, 1, 4),
  endsAt: DateTime.utc(2026, 8, 31, 18),
  sortOrder: 10,
  services: const [
    CollectionService(id: 's1', title: 'Чистка кондиционера', city: 'almaty', active: true),
    CollectionService(id: 's2', title: 'Мойка окон', city: 'almaty', active: false),
  ],
);

HomeOffer sampleOffer() => HomeOffer(
  id: 'o1',
  input: HomeOfferInput(
    serviceId: 's1',
    percent: 20,
    active: true,
    startsAt: DateTime.utc(2026, 12, 1, 4),
    endsAt: DateTime.utc(2027, 1, 15, 18),
    sortOrder: 5,
    partnerAgreement: 'Письмо партнёра от 20.11',
  ),
  serviceTitle: 'Чистка кондиционера',
  city: 'almaty',
  basePrice: 8000,
  discountedPrice: 6400,
  currency: 'KZT',
  priceType: 'fixed',
  live: true,
);

class FakeHomeApi implements HomeManagementApi {
  /// Saved layouts by city; '' is the common one.
  final layouts = <String, HomeLayout>{'': layoutOf(null)};
  final savedLayouts = <({String? city, List<HomeBlock> blocks})>[];
  final resets = <String>[];
  final savedCollections = <HomeCollection>[];
  final savedOffers = <({String? id, HomeOfferInput offer})>[];
  var collectionItems = <HomeCollection>[sampleCollection()];
  var offerItems = <HomeOffer>[sampleOffer()];
  Object? readError;
  Object? writeError;

  void _write() {
    if (writeError != null) throw writeError!;
  }

  void _read() {
    if (readError != null) throw readError!;
  }

  @override
  Future<HomeLayout> layout({String? city}) async {
    _read();
    return layouts[city ?? ''] ?? layoutOf(city, blocks: layouts['']!.blocks);
  }

  @override
  Future<HomeLayout> saveLayout(List<HomeBlock> blocks, {String? city}) async {
    _write();
    savedLayouts.add((city: city, blocks: blocks));
    return layouts[city ?? ''] = layoutOf(city, overridden: city != null, blocks: blocks);
  }

  @override
  Future<void> resetLayout(String city) async {
    _write();
    resets.add(city);
    layouts.remove(city);
  }

  @override
  Future<List<HomeCollection>> collections() async {
    _read();
    return collectionItems;
  }

  @override
  Future<HomeCollection> saveCollection(HomeCollection collection) async {
    _write();
    savedCollections.add(collection);
    return collection;
  }

  @override
  Future<List<HomeOffer>> offers() async {
    _read();
    return offerItems;
  }

  @override
  Future<HomeOffer> saveOffer(HomeOfferInput offer, {String? id}) async {
    _write();
    savedOffers.add((id: id, offer: offer));
    return sampleOffer();
  }
}

Widget homeScreen(FakeHomeApi api, {HomeCatalog? catalog, FakeBanners? banners}) =>
    Scaffold(body: HomeManagementScreen(api: api, catalog: catalog ?? HomeCatalog(), banners: banners ?? FakeBanners()));

Future<void> pumpHome(
  WidgetTester t,
  Widget screen, {
  Size size = const Size(400, 900),
  String lang = 'ru',
  Brightness brightness = Brightness.light,
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
    theme: zangarLightTheme(),
    darkTheme: zangarDarkTheme(),
    themeMode: brightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
    locale: Locale(lang),
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: screen,
  ));
  await t.pumpAndSettle();
}

/// Scrolls the list under [list] until [finder] is built and visible, then taps it.
Future<void> tapIn(WidgetTester t, String list, Finder finder) async {
  await reveal(t, list, finder);
  await t.tap(finder);
  await t.pumpAndSettle();
}

Future<void> reveal(WidgetTester t, String list, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    // The row may be above the viewport: start from the top.
    await t.drag(find.byKey(Key(list)), const Offset(0, 4000));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(finder, 200, scrollable: find.descendant(of: find.byKey(Key(list)), matching: find.byType(Scrollable)).first);
  }
  await t.ensureVisible(finder);
  await t.pumpAndSettle();
}
