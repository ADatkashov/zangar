import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart' show Icons, ThemeMode;
import 'package:zangar_client/booking/http_backend.dart';
import 'package:zangar_client/booking/models.dart';
import 'package:zangar_client/home/home_api.dart';
import 'package:zangar_client/home/home_controller.dart';
import 'package:zangar_client/home/home_models.dart';
import 'package:zangar_client/shell/offline_screen.dart';
import 'package:zangar_client/shell/scope.dart';
import 'package:zangar_client/ui/strings_booking.dart' show formatPrice;

import 'booking_test.dart' show FakeBackend, electrician, pause, signedIn;
import 'support/shell_steps.dart';

const _water = ServiceOffer(id: 'faucet', title: 'Установка смесителя', summary: 's', priceFromTenge: 6000, masterName: 'м');
const _light = ServiceOffer(id: 'light', title: 'Монтаж освещения', summary: 's', priceFromTenge: 5000, masterName: 'м');

const _eight = [
  HomeCategory(id: 'c1', title: 'Сантехника', icon: 'plumbing'),
  HomeCategory(id: 'c2', title: 'Электрика', icon: 'electrical'),
  HomeCategory(id: 'c3', title: 'Ремонт', icon: 'repair'),
  HomeCategory(id: 'c4', title: 'Уборка', icon: 'cleaning'),
  HomeCategory(id: 'c5', title: 'Сборка мебели', icon: 'furniture'),
  HomeCategory(id: 'c6', title: 'Мелкий ремонт', icon: 'handyman'),
  HomeCategory(id: 'c7', title: 'Климат (кондиционеры)', icon: 'climate'),
  HomeCategory(id: 'c8', title: 'Другие услуги', icon: 'other'),
];

HomeData _data({List<HomeBanner>? banners, int unread = 0, List<PopularService>? popular, List<HomeCategory> categories = _eight}) => HomeData(
      city: const HomeCity(slug: 'almaty', name: 'Алматы'),
      unread: unread,
      banners: banners ??
          const [
            HomeBanner(id: 'b1', title: 'Домашние услуги для вашего дома', subtitle: 'Проверенные мастера, гарантия и безопасная оплата', cta: 'Заказать услугу', action: BannerAction(type: 'catalog')),
            HomeBanner(id: 'b2', title: 'Скидка на уборку', subtitle: 'Только в этом месяце', cta: 'Выбрать', action: BannerAction(type: 'category', target: 'c4')),
          ],
      categories: categories,
      popular: popular ??
          const [
            PopularService(id: 'faucet', title: 'Установка смесителя', priceFromTenge: 6000, favorite: false),
            PopularService(id: 'light', title: 'Монтаж освещения', priceFromTenge: 5000, favorite: true),
          ],
    );

Future<FakeBackend> _open(WidgetTester t, {HomeData? data, Size size = const Size(400, 2400), double textScale = 1}) async {
  final b = FakeBackend(services: [_water, _light, electrician])..homeData = data ?? _data();
  await signedIn(t, b, openServices: false, size: size, textScale: textScale);
  await pause(t);
  return b;
}

void main() {
  testWidgets('home shows the city, banner, seven categories and "All", and the popular services with real prices', (t) async {
    await _open(t);
    expect(find.text('Алматы'), findsOneWidget);
    expect(find.text('Домашние услуги для вашего дома'), findsOneWidget);
    expect(find.text('Проверенные мастера, гарантия и безопасная оплата'), findsOneWidget);
    expect(find.text('Заказать услугу'), findsOneWidget);
    expect(find.text('Все'), findsNWidgets(2)); // the last circle and popular
    for (final title in ['Сантехника', 'Электрика', 'Ремонт', 'Уборка', 'Сборка мебели', 'Мелкий ремонт', 'Климат']) {
      expect(find.text(title), findsOneWidget, reason: title);
    }
    expect(find.text('Другие услуги'), findsNothing, reason: 'the eighth circle is "All"');
    expect(find.byKey(const Key('pay-banner')), findsNothing);
    expect(find.byKey(const Key('home-filters')), findsNothing);
    await t.scrollUntilVisible(find.text('Популярные услуги'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Установка смесителя'), findsOneWidget);
    expect(find.text('от ${formatPrice(6000)}'), findsOneWidget);
    expect(find.text('от ${formatPrice(5000)}'), findsOneWidget);
    expect(formatPrice(6000).replaceAll(RegExp(r'\s'), ' '), '6 000 ₸');
    for (final k in ['tab-home', 'tab-catalog', 'tab-requests', 'tab-profile']) {
      expect(find.byKey(Key(k)), findsOneWidget);
    }
    expect(find.text('Сервисы'), findsOneWidget);
  });

  testWidgets('no unread dot when the server counts no unread notifications', (t) async {
    await _open(t);
    expect(find.byKey(const Key('unread-dot')), findsNothing);
  });

  testWidgets('the unread dot appears when the server counts unread notifications', (t) async {
    await _open(t, data: _data(unread: 3));
    expect(find.byKey(const Key('unread-dot')), findsOneWidget);
  });

  Future<void> openFaucet(WidgetTester t) async {
    await t.scrollUntilVisible(find.text('Популярные услуги'), 200, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(find.byKey(const Key('popular-faucet')));
    await t.pump();
    await t.tap(find.byKey(const Key('popular-faucet')));
    await pause(t);
  }

  testWidgets('favourite: the popular card draws no heart; its service page saves it, and it survives a reload', (t) async {
    final b = await _open(t);
    expect(find.byKey(const Key('favorite-toggle')), findsNothing);
    await openFaucet(t);
    await t.tap(find.byKey(const Key('details-favorite')));
    await pause(t);
    expect(b.favorites, contains('faucet'));
    await t.tap(find.byKey(const Key('details-back')));
    await pause(t);
    // The screen reloads what the server stored (a new app start loads the same Home call).
    b.homeData = null; // the fake now derives favourites from its stored set
    await ShellScope.of(t.element(find.byKey(const Key('super-home')))).home.refresh();
    await pause(t);
    await openFaucet(t);
    expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
    await t.tap(find.byKey(const Key('details-favorite')));
    await pause(t);
    expect(b.favorites, isNot(contains('faucet')));
  });

  testWidgets('favourite: when the server refuses, the heart goes back and the user is told', (t) async {
    final b = await _open(t);
    b.favoriteError = const BookingApiException(500, 'http_500');
    await openFaucet(t);
    await t.tap(find.byKey(const Key('details-favorite')));
    await pause(t);
    expect(find.byIcon(Icons.favorite_border_rounded), findsOneWidget);
    expect(find.text('Не удалось обновить избранное. Попробуйте ещё раз.'), findsOneWidget);
  });

  testWidgets('the banner button, "Все" and a tile open the one catalog', (t) async {
    await _open(t);
    await t.tap(find.byKey(const Key('banner-cta')));
    await pause(t);
    expect(find.byKey(const Key('catalog')), findsOneWidget);
    await t.tap(find.byKey(const Key('catalog-back')));
    await pause(t);
    await tapOnHome(t, 'all-categories');
    await pause(t);
    expect(find.byKey(const Key('catalog')), findsOneWidget);
    await t.tap(find.byKey(const Key('catalog-back')));
    await pause(t);
    expect(find.byKey(const Key('super-home')), findsOneWidget);
    expect(find.byKey(const Key('all-categories')), findsOneWidget);
  });

  testWidgets('a popular card opens its service', (t) async {
    await _open(t);
    await t.scrollUntilVisible(find.text('Популярные услуги'), 200, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(find.text('Установка смесителя'));
    await t.pump();
    await t.tap(find.text('Установка смесителя'));
    await pause(t);
    expect(find.byKey(const Key('details-title')), findsOneWidget);
    expect(find.text('Установка смесителя'), findsWidgets);
  });

  testWidgets('swiping the banner moves the carousel dots', (t) async {
    await _open(t);
    expect(find.text('Скидка на уборку'), findsNothing);
    await t.fling(find.byKey(const Key('home-banners')), const Offset(-400, 0), 1500);
    await pause(t);
    expect(find.text('Скидка на уборку'), findsOneWidget);
  });

  testWidgets('offline with nothing to show covers the shell until a retry reaches the server', (t) async {
    final b = FakeBackend(services: [_water])..homeError = const BookingApiException(503, 'http_503');
    await signedIn(t, b, openServices: false);
    await pause(t);
    b.homeError = Exception('offline');
    await t.tap(find.byKey(const Key('home-retry')));
    await pause(t);
    expect(find.byType(OfflineScreen), findsOneWidget);
    expect(find.text('Нет подключения к интернету'), findsOneWidget);
    expect(find.byKey(const Key('tab-requests')).hitTestable(), findsNothing); // the frame has no tab bar
    b.homeError = null;
    b.homeData = _data();
    await t.tap(find.byKey(const Key('home-retry')));
    await pause(t);
    expect(find.byType(OfflineScreen), findsNothing);
    expect(find.byKey(const Key('tab-requests')).hitTestable(), findsOneWidget);
  });

  testWidgets('loading shows skeletons first, an error shows retry, and retry loads the real data', (t) async {
    final b = FakeBackend(services: [_water])..homeError = const BookingApiException(503, 'http_503');
    await signedIn(t, b, openServices: false);
    await pause(t);
    expect(find.byKey(const Key('home-error')), findsOneWidget);
    expect(find.text('Не удалось загрузить главный экран'), findsOneWidget);
    b.homeError = null;
    b.homeData = _data();
    await t.tap(find.byKey(const Key('home-retry')));
    await pause(t);
    expect(find.byKey(const Key('home-error')), findsNothing);
    expect(find.byKey(const Key('all-categories')), findsOneWidget);
  });

  testWidgets('loading state is a skeleton, not a spinner of invented data', (t) async {
    final b = FakeBackend(services: [_water]);
    await signedIn(t, b, openServices: false);
    final c = ShellScope.of(t.element(find.byKey(const Key('super-home')))).home;
    c.clear();
    await t.pump();
    expect(find.byKey(const Key('home-loading')), findsOneWidget);
    expect(find.text('Установка смесителя'), findsNothing);
  });

  testWidgets('a failed refresh keeps the previous real data and says so', (t) async {
    final b = await _open(t);
    b.homeError = const BookingApiException(500, 'http_500');
    await ShellScope.of(t.element(find.byKey(const Key('super-home')))).home.refresh();
    await pause(t);
    expect(find.byKey(const Key('home-stale')), findsOneWidget);
    expect(find.byKey(const Key('all-categories')), findsOneWidget);
  });

  testWidgets('empty blocks are hidden entirely, without invented content', (t) async {
    await _open(t, data: _data(banners: const [], popular: const [], categories: const []));
    expect(find.byKey(const Key('banner-cta')), findsNothing);
    expect(find.byKey(const Key('all-categories')), findsNothing);
    expect(find.text('Популярные услуги'), findsNothing);
  });

  testWidgets('pull to refresh reloads the home data', (t) async {
    final b = await _open(t);
    final before = b.homeLoads;
    await t.fling(find.byKey(const Key('super-home')), const Offset(0, 500), 1000);
    await pause(t);
    expect(b.homeLoads, greaterThan(before));
  });

  testWidgets('switching the language reloads the server texts in that language', (t) async {
    final b = await _open(t);
    expect(b.homeLang, 'ru');
    ShellScope.of(t.element(find.byKey(const Key('super-home')))).settings.setLanguage('kk');
    await pause(t);
    expect(b.homeLang, 'kk');
    expect(find.text('Барлығы'), findsWidgets);
  });

  for (final (name, size, scale, dark) in [('320 dp at 200% text', const Size(320, 568), 2.0, false), ('dark 360 dp', const Size(360, 800), 1.0, true), ('tablet 800 dp', const Size(800, 1000), 1.0, false)]) {
    testWidgets('layout does not overflow: $name', (t) async {
      await _open(t, size: size, textScale: scale);
      if (dark) {
        ShellScope.of(t.element(find.byKey(const Key('super-home')))).settings.setTheme(ThemeMode.dark);
        await pause(t);
      }
      await t.scrollUntilVisible(find.text('Популярные услуги'), 300, scrollable: find.byType(Scrollable).first);
      await t.drag(find.byKey(const Key('super-home')), const Offset(0, -800));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  }

  group('HTTP contract', () {
    http.Response json(Object? b, [int code = 200]) => http.Response(jsonEncode(b), code, headers: {'content-type': 'application/json; charset=utf-8'});

    test('home parses the server answer and asks in the user language', () async {
      late Uri seen;
      final api = HttpBackend(
        baseUrl: 'https://x.test',
        send: (build) async {
          final r = build();
          seen = r.url;
          return json({
            'city': {'slug': 'almaty', 'name': 'Алматы'},
            'unreadNotifications': 2,
            'banners': [
              {'id': 'b', 'title': 'T', 'subtitle': 'S', 'cta': 'C', 'imageUrl': null, 'action': {'type': 'catalog', 'target': null}},
            ],
            'categories': [
              {'id': 'k', 'title': 'Сантехника', 'icon': 'plumbing'},
            ],
            'popular': [
              {'id': 'p', 'title': 'Установка смесителя', 'priceFrom': 6000, 'currency': 'KZT', 'imageUrl': 'https://r2.test/catalog/services/p/cover?X-Amz-Signature=abc', 'favorite': true},
            ],
          });
        },
      );
      final d = await api.home('kk');
      expect(seen.path, '/api/v1/me/home');
      expect(seen.queryParameters['lang'], 'kk');
      expect(d.city.name, 'Алматы');
      expect(d.unread, 2);
      expect(d.banners.single.action.type, 'catalog');
      expect(d.categories.single.icon, 'plumbing');
      expect(d.popular.single.favorite, isTrue);
      expect(d.popular.single.priceFromTenge, 6000);
      // The signature changes on every call, the picture does not: the image cache keys on host + path.
      expect(d.popular.single.imageCacheKey, 'r2.test/catalog/services/p/cover');
    });

    test('favourites use PUT to add and DELETE to remove; a refusal is an error', () async {
      final seen = <String>[];
      var code = 204;
      final api = HttpBackend(baseUrl: 'https://x.test', send: (build) async {
        final r = build();
        seen.add('${r.method} ${r.url.path}');
        return http.Response('', code);
      });
      await api.setFavorite('p1', true);
      await api.setFavorite('p1', false);
      expect(seen, ['PUT /api/v1/me/favorites/p1', 'DELETE /api/v1/me/favorites/p1']);
      code = 404;
      await expectLater(api.setFavorite('gone', true), throwsA(isA<BookingApiException>()));
    });
  });

  test('HomeController: a newer load wins over an older one still in flight', () async {
    final b = FakeBackend(services: [_water])..homeData = _data();
    final c = HomeController(b);
    final first = c.load('ru');
    final second = c.load('kk');
    await Future.wait([first, second]);
    expect(b.homeLang, 'kk');
    expect(c.data, isNotNull);
  });

  group('HomeController favourites', () {
    test('quick opposite taps end with the last tap on the server (writes are serialized)', () async {
      final api = _SlowApi(_data());
      final c = HomeController(api);
      await c.load('ru');
      final id = c.data!.popular.first.id;
      final first = c.toggleFavorite(id); // -> true
      final second = c.toggleFavorite(id); // -> false, queued behind the first
      await _tick();
      api.finishAll();
      await _tick();
      api.finishAll();
      await Future.wait([first, second]);
      expect(api.calls.last, false);
      expect(c.data!.popular.first.favorite, false);
      expect(api.serverFavorite, false);
    });

    test('a refresh that started before a tap does not undo it', () async {
      final api = _SlowApi(_data());
      final c = HomeController(api);
      await c.load('ru');
      final id = c.data!.popular.first.id;
      api.holdHome = true;
      final reload = c.refresh(); // reads favorite=false
      await _tick();
      final tap = c.toggleFavorite(id);
      await _tick();
      api.finishAll();
      await Future.wait([reload, tap]);
      expect(c.data!.popular.first.favorite, true);
    });

    test('a failure restores the last confirmed value, not an older tap', () async {
      final api = _SlowApi(_data())..failWrites = true;
      final c = HomeController(api);
      await c.load('ru');
      final id = c.data!.popular.first.id;
      final f = c.toggleFavorite(id);
      await _tick();
      api.finishAll();
      await f;
      expect(c.data!.popular.first.favorite, false);
      expect(c.favoriteFailed, true);
    });

    test('a failure that completes after sign-out is ignored', () async {
      final api = _SlowApi(_data())..failWrites = true;
      final c = HomeController(api);
      await c.load('ru');
      final id = c.data!.popular.first.id;
      final f = c.toggleFavorite(id);
      await _tick();
      c.clear(); // another account signs in
      await c.load('ru');
      api.finishAll();
      await f;
      expect(c.favoriteFailed, false);
      expect(c.data!.popular.first.favorite, false);
    });
  });
}

Future<void> _tick() => Future<void>.delayed(const Duration(milliseconds: 5));

class _SlowApi implements HomeApi {
  _SlowApi(this._data);
  final HomeData _data;
  bool failWrites = false;
  bool holdHome = false;
  bool serverFavorite = false;
  final calls = <bool>[];
  final _pending = <Completer<void>>[];

  void finishAll() {
    for (final c in List.of(_pending)) {
      c.complete();
    }
    _pending.clear();
  }

  @override
  Future<HomeData> home(String lang) async {
    final snapshot = _data.copyWith(popular: [for (final p in _data.popular) p.withFavorite(serverFavorite)]);
    if (holdHome) {
      final c = Completer<void>();
      _pending.add(c);
      await c.future;
    }
    return snapshot;
  }

  @override
  Future<void> setFavorite(String serviceId, bool favorite) async {
    calls.add(favorite);
    final c = Completer<void>();
    _pending.add(c);
    await c.future;
    if (failWrites) throw StateError('refused');
    serverFavorite = favorite;
  }

  @override
  Future<ServiceOffer> service(String id) => throw UnimplementedError();
}
