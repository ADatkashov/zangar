import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/booking/http_backend.dart' show HttpBackend;
import 'package:zangar_client/booking/repository.dart' show NotConnectedBackend;
import 'package:zangar_client/catalog/catalog_repository.dart' show CatalogService, CatalogServicePage;
import 'package:zangar_client/checkout/scope.dart' show CheckoutScope;
import 'package:zangar_client/home/home_controller.dart' show HomeController;
import 'package:zangar_client/search/search_api.dart';
import 'package:zangar_client/search/search_controller.dart';
import 'package:zangar_client/search/search_models.dart';
import 'package:zangar_client/search/search_screen.dart';
import 'package:zangar_client/shell/address_book.dart' show AddressBook;
import 'package:zangar_client/shell/app_settings.dart' show AppSettings;
import 'package:zangar_client/shell/notification_center.dart' show NotificationCenter;
import 'package:zangar_client/shell/scope.dart' show ShellScope;
import 'package:zangar_client/shell/support_center.dart' show SupportCenter;
import 'package:zangar_client/shell/user_profile.dart' show UserProfile;
import 'package:zangar_client/ui/theme.dart';

import 'booking_test.dart' show FakeBackend, electrician, pause, signedIn;
import 'checkout_fakes.dart';

import 'denied_backend.dart';
import 'support/shell_steps.dart';

CatalogService service(String id) => CatalogService(id: id, title: 'Услуга $id', description: 'Описание', priceFromTenge: 5000, rating: 4.8, reviewCount: 3);

class FakeSearchApi implements SearchApi {
  final servicesLog = <({String query, String sort, int page, int? minPrice, int? maxPrice, double? minRating})>[];
  final mastersLog = <String>[];
  final companiesLog = <String>[];
  Object? servicesError;
  bool mastersFirstPageOnly = true;

  @override
  Future<CatalogServicePage> searchServices({required String lang, String? city, required String query, required String sort, required int page, int size = 20, int? minPrice, int? maxPrice, double? minRating}) async {
    servicesLog.add((query: query, sort: sort, page: page, minPrice: minPrice, maxPrice: maxPrice, minRating: minRating));
    if (servicesError != null) throw servicesError!;
    final all = [service('s1'), service('s2').withFavorite(true), service('s3')];
    final filtered = all.where((s) {
      if (query.isNotEmpty && !s.title.contains(query)) return false;
      if (minPrice != null && s.priceFromTenge < minPrice) return false;
      if (maxPrice != null && s.priceFromTenge > maxPrice) return false;
      if (minRating != null && (s.rating == null || s.rating! < minRating)) return false;
      return true;
    }).toList();
    return CatalogServicePage(city: city ?? 'almaty', total: filtered.length, items: filtered, hasMore: false);
  }

  @override
  Future<MasterPage> searchMasters({required String lang, String? city, required String query, required int page, int size = 20}) async {
    mastersLog.add(query);
    final all = [
      CatalogMaster(id: 'm1', name: 'Алмат С.', specialty: 'Сантехник', verified: true, rating: 4.9, reviewCount: 21, experienceYears: 7, partnerName: 'FixCo'),
      CatalogMaster(id: 'm2', name: 'Болат Н.', specialty: 'Электрик', verified: false, reviewCount: 0),
    ];
    final filtered = query.isEmpty ? all : all.where((m) => (m.specialty ?? '').contains(query) || m.name.contains(query)).toList();
    return MasterPage(city: city ?? 'almaty', total: filtered.length, items: filtered, hasMore: false);
  }

  @override
  Future<CompanyPage> searchCompanies({String? city, required String query, required int page, int size = 20}) async {
    companiesLog.add(query);
    final all = [
      CatalogCompany(id: 'c1', name: 'FixCo', city: city ?? 'almaty', serviceCount: 4, rating: 4.7, reviewCount: 30),
      CatalogCompany(id: 'c2', name: 'ДомСервис', city: city ?? 'almaty', serviceCount: 2, reviewCount: 0),
    ];
    final filtered = query.isEmpty ? all : all.where((c) => c.name.contains(query)).toList();
    return CompanyPage(city: city ?? 'almaty', total: filtered.length, items: filtered, hasMore: false);
  }
}

void main() {
  group('CatalogSearchController', () {
    test('query loads the services tab; tabs load lazily; totals are per tab', () async {
      final api = FakeSearchApi();
      final ctl = CatalogSearchController(api)..lang = 'ru';
      await ctl.setQuery('Сантехник');
      expect(ctl.services, isEmpty); // no fixture title contains the query
      expect(api.servicesLog.last.query, 'Сантехник');
      await ctl.setQuery('');
      expect(ctl.services, hasLength(3));
      expect(ctl.totalOf(SearchTab.services), 3);
      expect(ctl.totalOf(SearchTab.masters), isNull); // not loaded yet
      expect(api.mastersLog, isEmpty);
      await ctl.selectTab(SearchTab.masters);
      expect(ctl.masters, hasLength(2));
      expect(ctl.totalOf(SearchTab.masters), 2);
      expect(api.mastersLog, ['']); // the same query text is sent as-is to every tab
    });

    test('a new query resets every tab; sort resets services and reaches the wire', () async {
      final api = FakeSearchApi();
      final ctl = CatalogSearchController(api)..lang = 'ru';
      await ctl.setQuery('');
      await ctl.setSort(ServiceSort.priceAsc);
      expect(api.servicesLog.last.sort, 'price_asc');
      await ctl.setQuery('zzzz');
      expect(ctl.services, isEmpty); // no fixture title contains the query
      expect(api.servicesLog.last.query, 'zzzz');
      expect(api.servicesLog.last.sort, 'price_asc'); // sort survives a query change
    });

    test('filters reach the wire, reset services and count as active', () async {
      final api = FakeSearchApi();
      final ctl = CatalogSearchController(api)..lang = 'ru';
      await ctl.setQuery('');
      await ctl.setFilters(minPrice: 4000, maxPrice: 9000, minRating: 4.5);
      expect(api.servicesLog.last.minPrice, 4000);
      expect(api.servicesLog.last.maxPrice, 9000);
      expect(api.servicesLog.last.minRating, 4.5);
      expect(ctl.activeFilterCount, 3);
      expect(ctl.services, hasLength(3)); // fixtures: 5000 ₸, rating 4.8 pass all three
      await ctl.setFilters(minRating: 4.9);
      expect(ctl.services, isEmpty); // rating 4.8 < 4.9 filters everything out
      await ctl.setFilters();
      expect(ctl.activeFilterCount, 0);
      expect(ctl.services, hasLength(3));
    });

    test('a failed tab load is an honest error state; retry recovers', () async {
      final api = FakeSearchApi()..servicesError = Exception('offline');
      final ctl = CatalogSearchController(api)..lang = 'ru';
      await ctl.setQuery('');
      expect(ctl.failed, isTrue);
      expect(ctl.services, isEmpty);
      api.servicesError = null;
      await ctl.retry();
      expect(ctl.failed, isFalse);
      expect(ctl.services, hasLength(3));
    });

  });

  group('HttpBackend search wire format', () {
    for (final status in [401, 403]) {
      test('all search tabs propagate HTTP $status', () async {
        final (api, denied) = deniedBackend(status);
        await expectLater(api.searchServices(lang: 'kk', query: 'Fix', sort: 'price_asc', page: 0), denied);
        await expectLater(api.searchMasters(lang: 'ru', query: '', page: 0), denied);
        await expectLater(api.searchCompanies(query: 'Fix', page: 0), denied);
      });
    }

    test('services sort, masters and companies paths and params', () async {
      final seen = <String>[];
      Future<http.Response> send(http.BaseRequest Function() build) async {
        final r = build();
        seen.add('${r.method} ${r.url}');
        final Object payload;
        if (r.url.path.endsWith('/masters')) {
          payload = {'city': 'almaty', 'total': 1, 'hasMore': false, 'items': [{'id': 'm1', 'name': 'Алмат С.', 'photoUrl': null, 'specialty': 'Сантехник', 'verified': true, 'rating': 4.9, 'reviewCount': 21, 'experienceYears': 7, 'partnerName': 'FixCo'}]};
        } else if (r.url.path.endsWith('/companies')) {
          payload = {'city': 'almaty', 'total': 1, 'hasMore': false, 'items': [{'id': 'c1', 'name': 'FixCo', 'city': 'almaty', 'serviceCount': 4, 'rating': 4.7, 'reviewCount': 30, 'imageUrl': null}]};
        } else {
          payload = {'city': 'almaty', 'total': 0, 'hasMore': false, 'items': []};
        }
        return http.Response(jsonEncode(payload), 200, headers: {'content-type': 'application/json; charset=utf-8'});
      }

      final api = HttpBackend(baseUrl: 'https://x.test', send: send);
      await api.searchServices(lang: 'kk', city: 'astana', query: 'кран', sort: 'price_asc', page: 2, size: 10);
      final masters = await api.searchMasters(lang: 'ru', query: '', page: 0);
      final companies = await api.searchCompanies(query: 'Fix', page: 1);
      expect(masters.items.single.name, 'Алмат С.');
      expect(companies.items.single.serviceCount, 4);
      expect(seen, [
        'GET https://x.test/api/v1/me/catalog/services?lang=kk&city=astana&query=%D0%BA%D1%80%D0%B0%D0%BD&sort=price_asc&page=2&size=10',
        'GET https://x.test/api/v1/me/catalog/masters?lang=ru&page=0&size=20',
        'GET https://x.test/api/v1/me/catalog/companies?query=Fix&page=1&size=20',
      ]);
    });
  });

  group('SearchScreen', () {
    Future<void> pumpScreen(WidgetTester t, SearchApi api, {String initialQuery = ''}) async {
      t.view.physicalSize = const Size(400, 1100) * 2;
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      t.platformDispatcher.localesTestValue = [const Locale('ru')];
      addTearDown(t.platformDispatcher.clearLocalesTestValue);
      await t.pumpWidget(
        MaterialApp(
          theme: zangarLightTheme(),
          locale: const Locale('ru'),
          supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: ShellScope(
            settings: AppSettings(),
            addresses: AddressBook(),
            profile: UserProfile(),
            notifications: NotificationCenter(),
            support: SupportCenter(),
            home: HomeController(const NotConnectedBackend()),
            child: CheckoutScope(
              picker: FakePicker(),
              uploader: FakeUploader(),
              location: FakeLocation(),
              mapBuilder: FakeMapHandle().builder,
              child: SearchScreen(api: api, initialQuery: initialQuery),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
    }

    testWidgets('services tab, masters tab, sort sheet', (t) async {
      final api = FakeSearchApi();
      await pumpScreen(t, api);
      expect(find.byKey(const Key('search-screen')), findsOneWidget);
      expect(find.text('Услуга s1'), findsOneWidget);
      expect(find.text('Услуги'), findsOneWidget); // no counts on the chips
      expect(find.text('Найдено: 3'), findsOneWidget);
      expect(find.text('Описание'), findsNothing); // the card names the category, not the description

      await t.tap(find.byKey(const Key('search-tab-masters')));
      await t.pumpAndSettle();
      expect(find.text('Алмат С.'), findsOneWidget);
      expect(find.text('Сантехник'), findsNothing); // 127:103034: no specialty on the row
      expect(find.byKey(const Key('search-sort')), findsNothing); // sort is a services-tab control

      await t.tap(find.byKey(const Key('search-tab-companies')));
      await t.pumpAndSettle();
      expect(find.text('FixCo'), findsOneWidget);

      await t.tap(find.byKey(const Key('search-tab-services')));
      await t.pumpAndSettle();
      await t.dragUntilVisible(
        find.byKey(const Key('search-sort')),
        find.byType(SingleChildScrollView).first,
        const Offset(-200, 0),
      );
      await t.tap(find.byKey(const Key('search-sort')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('search-sort-price_desc')));
      await t.pumpAndSettle();
      expect(api.servicesLog.last.sort, 'price_desc');
    });

    testWidgets('filters sheet: price range + min rating apply to the query', (t) async {
      final api = FakeSearchApi();
      await pumpScreen(t, api);
      await t.tap(find.byKey(const Key('search-filters')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('filter-min-price')), '9000');
      await t.enterText(find.byKey(const Key('filter-max-price')), '1000');
      await t.tap(find.byKey(const Key('filter-apply')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('filter-error')), findsOneWidget); // max < min is rejected in the sheet
      await t.enterText(find.byKey(const Key('filter-min-price')), '4000');
      await t.enterText(find.byKey(const Key('filter-max-price')), '9000');
      await t.tap(find.byKey(const Key('filter-rating-45')));
      await t.tap(find.byKey(const Key('filter-apply')));
      await t.pumpAndSettle();
      expect(api.servicesLog.last.minPrice, 4000);
      expect(api.servicesLog.last.maxPrice, 9000);
      expect(api.servicesLog.last.minRating, 4.5);
      expect(find.textContaining('Фильтры •'), findsNothing); // no such link on the frame
    });

    testWidgets('typing debounces into a new server query; empty results are honest', (t) async {
      final api = FakeSearchApi();
      await pumpScreen(t, api);
      await t.enterText(find.byKey(const Key('search-input')), 'zzzz');
      await t.pump(const Duration(milliseconds: 350));
      await t.pumpAndSettle();
      expect(api.servicesLog.last.query, 'zzzz');
      expect(find.byKey(const Key('search-empty')), findsOneWidget);
    });

    testWidgets('search keeps the tab bar: back returns to where it was opened, a tab switches the shell', (t) async {
      await signedIn(t, FakeBackend(services: [electrician]), openServices: false, size: const Size(400, 1000));
      Future<void> open() async {
        // Home's field leads to the catalog; its search action opens the search screen.
        await t.tap(find.byKey(const Key('home-search')));
        await pause(t);
        await t.enterText(find.byKey(const Key('catalog-search')), 'кран');
        await t.testTextInput.receiveAction(TextInputAction.search);
        await pause(t);
        expect(find.byKey(const Key('search-screen')), findsOneWidget);
        expect(find.byKey(const Key('tab-catalog')), findsOneWidget);
      }

      await open();
      await t.binding.handlePopRoute();
      await pause(t);
      expect(find.byKey(const Key('search-screen')), findsNothing);
      expect(find.byKey(const Key('catalog-search')), findsOneWidget);

      await t.tap(find.byKey(const Key('tab-home')));
      await pause(t);
      await open();
      await t.tap(find.byKey(const Key('tab-catalog')));
      await pause(t);
      expect(find.byKey(const Key('search-screen')), findsNothing);
      expect(find.byKey(const Key('services-hub')), findsOneWidget);

      await t.tap(find.byKey(const Key('tab-home')));
      await pause(t);
      await open();
      await t.tap(find.byKey(const Key('tab-requests')));
      await pause(t);
      expect(find.byKey(const Key('search-screen')), findsNothing);
      expect(find.byKey(const Key('orders-tab-completed')), findsOneWidget);
    });

    testWidgets('catalog search submit opens the full-screen search (honest not-connected state)', (t) async {
      await signedIn(t, FakeBackend(services: [electrician]), openServices: false, size: const Size(400, 1000));
      await openCatalogTab(t);
      await pause(t);
      await t.enterText(find.byKey(const Key('catalog-search')), 'кран');
      await t.testTextInput.receiveAction(TextInputAction.search);
      await pause(t);
      expect(find.byKey(const Key('search-screen')), findsOneWidget);
      // FakeBackend is not a SearchApi: the screen must say so via its error state, never invent rows.
      expect(find.byKey(const Key('search-error')), findsOneWidget);
    });
  });
}
