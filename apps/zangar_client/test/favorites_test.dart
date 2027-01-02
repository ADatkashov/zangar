import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/booking/http_backend.dart' show HttpBackend;
import 'package:zangar_client/catalog/catalog_repository.dart' show CatalogService;
import 'package:zangar_client/favorites/favorites_api.dart';
import 'package:zangar_client/favorites/favorites_controller.dart';
import 'package:zangar_client/favorites/favorites_screen.dart';
import 'package:zangar_client/search/search_models.dart' show CatalogMaster;
import 'package:zangar_client/ui/theme.dart';

CatalogService service(String id, String title) => CatalogService(id: id, title: title, description: 'Описание $id', priceFromTenge: 5000, rating: 4.8, reviewCount: 12, favorite: true);

class FakeFavoritesApi implements FavoritesApi {
  FakeFavoritesApi(this.items);
  List<CatalogService> items;
  final removed = <String>[];
  Object? removeError;
  Object? loadError;
  int loadCalls = 0;

  @override
  Future<List<CatalogService>> listFavorites(String lang) async {
    loadCalls++;
    if (loadError != null) throw loadError!;
    return List.of(items);
  }

  @override
  Future<void> setFavorite(String serviceId, bool favorite) async {
    if (removeError != null) throw removeError!;
    removed.add(serviceId);
    items = items.where((s) => s.id != serviceId).toList();
  }

  List<CatalogMaster> masters = [];
  final masterCities = <String?>[];

  @override
  Future<List<CatalogMaster>> listFavoriteMasters(String lang, {String? city}) async {
    masterCities.add(city);
    if (loadError != null) throw loadError!;
    return List.of(masters);
  }

  @override
  Future<void> setMasterFavorite(String masterId, bool favorite) async {
    if (removeError != null) throw removeError!;
    removed.add(masterId);
  }
}

void main() {
  group('FavoritesController', () {
    test('load keeps the server order; a failed silent refresh keeps the list', () async {
      final api = FakeFavoritesApi([service('b', 'Электрик'), service('a', 'Сантехник')]);
      final ctl = FavoritesController(api);
      await ctl.load('ru');
      expect(ctl.items.map((s) => s.id), ['b', 'a']);
      expect(ctl.failed, isFalse);
      api.loadError = Exception('offline');
      await ctl.load('ru', silent: true);
      expect(ctl.items, hasLength(2));
      expect(ctl.failed, isFalse);
    });

    test('a failed first load is an honest error state', () async {
      final ctl = FavoritesController(FakeFavoritesApi([])..loadError = Exception('offline'));
      await ctl.load('ru');
      expect(ctl.failed, isTrue);
      expect(ctl.items, isEmpty);
      expect(ctl.loading, isFalse);
    });

    test('remove is optimistic and rolls back on a server refusal', () async {
      final api = FakeFavoritesApi([service('a', 'Сантехник'), service('b', 'Электрик')]);
      final ctl = FavoritesController(api);
      await ctl.load('ru');
      api.removeError = Exception('offline');
      await ctl.remove('a');
      expect(ctl.items.map((s) => s.id), ['a', 'b']); // restored at its old position
      expect(ctl.removeFailed, isTrue);
      api.removeError = null;
      await ctl.remove('a');
      expect(ctl.items.map((s) => s.id), ['b']);
      expect(ctl.removeFailed, isFalse);
      expect(api.removed, ['a']);
    });
  });

  group('HttpBackend favorites wire format', () {
    test('GET /me/favorites with lang; items parsed like the catalog', () async {
      final seen = <String>[];
      Future<http.Response> send(http.BaseRequest Function() build) async {
        final r = build();
        seen.add('${r.method} ${r.url}');
        return http.Response(
          jsonEncode([
            {'id': 's1', 'title': 'Электрик', 'description': 'Монтаж', 'categoryId': null, 'priceFrom': 6000, 'priceType': 'from', 'currency': 'KZT', 'imageUrl': null, 'rating': 4.9, 'reviewCount': 7, 'favorite': true},
          ]),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }

      final api = HttpBackend(baseUrl: 'https://x.test', send: send);
      final list = await api.listFavorites('kk');
      expect(list.single.title, 'Электрик');
      expect(list.single.priceFromTenge, 6000);
      expect(list.single.favorite, isTrue);
      expect(seen, ['GET https://x.test/api/v1/me/favorites?lang=kk']);
    });

    test('GET /me/favorite-masters with lang and city', () async {
      final seen = <String>[];
      Future<http.Response> send(http.BaseRequest Function() build) async {
        final r = build();
        seen.add('${r.method} ${r.url}');
        return http.Response(
          jsonEncode([
            {'id': 'm1', 'name': 'Ерлан С.', 'photoUrl': null, 'specialty': null, 'verified': true, 'rating': 4.9, 'reviewCount': 7, 'favorite': true},
          ]),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }

      final list = await HttpBackend(baseUrl: 'https://x.test', send: send).listFavoriteMasters('ru', city: 'almaty');
      expect(list.single.name, 'Ерлан С.');
      expect(seen, ['GET https://x.test/api/v1/me/favorite-masters?lang=ru&city=almaty']);
    });
  });

  group('FavoritesScreen', () {
    Future<void> pumpScreen(WidgetTester t, FavoritesApi api) async {
      t.view.physicalSize = const Size(400, 800) * 2;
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
          home: FavoritesScreen(api: api),
        ),
      );
      await t.pumpAndSettle();
    }

    testWidgets('shows the favourites, removes one by the heart, and an empty state when none are left', (t) async {
      final api = FakeFavoritesApi([service('a', 'Сантехник'), service('b', 'Электрик')]);
      await pumpScreen(t, api);
      expect(find.byKey(const Key('favorites-screen')), findsOneWidget);
      expect(find.text('Сантехник'), findsOneWidget);
      expect(find.text('Электрик'), findsOneWidget);

      await t.tap(find.byKey(const Key('favorite-remove-a')));
      await t.pumpAndSettle();
      expect(api.removed, ['a']);
      expect(find.text('Сантехник'), findsNothing);

      await t.tap(find.byKey(const Key('favorite-remove-b')));
      await t.pumpAndSettle();
      expect(api.removed, ['a', 'b']);
      expect(find.byKey(const Key('favorites-empty')), findsOneWidget);
      expect(find.text('В избранном пусто'), findsOneWidget);
    });

    testWidgets('a failed load shows the error with a retry that recovers', (t) async {
      final api = FakeFavoritesApi([service('a', 'Сантехник')])..loadError = Exception('offline');
      await pumpScreen(t, api);
      expect(find.byKey(const Key('favorites-error')), findsOneWidget);
      api.loadError = null;
      await t.tap(find.byKey(const Key('favorites-retry')));
      await t.pumpAndSettle();
      expect(find.text('Сантехник'), findsOneWidget);
    });

    testWidgets('a failed removal restores the card and explains why', (t) async {
      final api = FakeFavoritesApi([service('a', 'Сантехник')])..removeError = Exception('offline');
      await pumpScreen(t, api);
      await t.tap(find.byKey(const Key('favorite-remove-a')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('Сантехник'), findsOneWidget);
      expect(find.textContaining('Не удалось убрать услугу из избранного'), findsOneWidget);
    });

    testWidgets('«Мастера» loads the marked masters when opened and removes one', (t) async {
      final api = FakeFavoritesApi([service('a', 'Сантехник')])
        ..masters = const [CatalogMaster(id: 'm1', name: 'Ерлан С.', verified: true, rating: 4.9, reviewCount: 7)];
      await pumpScreen(t, api);
      expect(api.masterCities, isEmpty);

      await t.tap(find.byKey(const Key('favorites-tab-masters')));
      await t.pumpAndSettle();
      expect(find.text('Ерлан С.'), findsOneWidget);
      expect(find.textContaining('4,9'), findsOneWidget);
      expect(find.text('Сантехник'), findsNothing);

      await t.tap(find.byKey(const Key('favorite-remove-m1')));
      await t.pumpAndSettle();
      expect(api.removed, ['m1']);
      expect(find.byKey(const Key('favorites-empty')), findsOneWidget);
      expect(find.text('Нажмите на сердце в профиле мастера.'), findsOneWidget);
    });
  });
}
