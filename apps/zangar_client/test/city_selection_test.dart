import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/app.dart';
import 'package:zangar_client/auth/auth_controller.dart';
import 'package:zangar_client/booking/http_backend.dart';
import 'package:zangar_client/shell/app_settings.dart';

import 'booking_test.dart' show pause;
import 'support.dart';
import 'support/shell_steps.dart';

const _names = {'almaty': 'Алматы', 'astana': 'Астана'};

/// Home Services as far as the city is concerned: the profile city wins when `city` is omitted, guests
/// cannot write it, and `/services` alone knows nothing about the profile.
class _CityServer {
  _CityServer(this.signedIn);

  final bool Function() signedIn;
  String profileCity = 'almaty';
  bool homeDown = false;
  final requests = <http.Request>[];

  Iterable<Uri> urls(String path) => [for (final r in requests) if (r.url.path == path) r.url];

  Future<http.Response> handle(http.BaseRequest base) async {
    final r = base as http.Request;
    requests.add(r);
    final q = r.url.queryParameters;
    final city = q['city'] ?? (signedIn() ? profileCity : 'almaty');
    final empty = {'city': city, 'total': 0, 'items': <Object>[], 'page': 0, 'size': 20, 'hasMore': false, 'categories': <Object>[]};
    switch (r.url.path) {
      case '/api/v1/me/home':
        if (homeDown) return _json({'code': 'down'}, 503);
        return _json({'city': {'slug': city, 'name': _names[city]}, 'unreadNotifications': 0, 'banners': <Object>[], 'categories': <Object>[], 'popular': <Object>[]});
      case '/api/v1/me/geo/cities':
        return _json([for (final e in _names.entries) {'slug': e.key, 'name': e.value}]);
      case '/api/v1/me/profile/city':
        if (!signedIn()) return _json({'code': 'unauthorized'}, 401);
        profileCity = (jsonDecode(r.body) as Map)['city'] as String;
        return _json({'city': profileCity});
      case '/api/v1/me/profile':
        if (!signedIn()) return _json({'code': 'unauthorized'}, 401);
        return _json({'displayName': 'Алия', 'surname': null, 'city': profileCity});
      case '/api/v1/me/catalog/categories':
      case '/api/v1/me/catalog/services':
      case '/api/v1/me/catalog/masters':
      case '/api/v1/me/catalog/companies':
        return _json(empty);
      case '/api/v1/services':
        return _json(<Object>[]);
      default:
        return _json({'code': 'not_found'}, 404);
    }
  }

  static http.Response _json(Object body, [int status = 200]) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status, headers: {'content-type': 'application/json'});
}

/// One install: the keystore outlives restarts of the app.
class _Phone {
  final harness = Harness();
  late final server = _CityServer(() => harness.controller.phase == SignInPhase.signedIn);

  Future<void> start(WidgetTester t) async {
    t.view.physicalSize = const Size(400, 1000) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    t.platformDispatcher.localesTestValue = [const Locale('ru')];
    addTearDown(t.platformDispatcher.clearLocalesTestValue);
    await t.pumpWidget(const SizedBox()); // drop the previous process
    harness.rebuild();
    final backend = HttpBackend(baseUrl: 'https://x.test', send: (build) => server.handle(build()));
    final settings = AppSettings(store: harness.store);
    await settings.load();
    await settings.setWelcomeSeen();
    await t.pumpWidget(ZangarApp(controller: harness.controller, catalog: backend, api: backend, settings: settings, ordersPoll: Duration.zero));
    await harness.controller.bootstrap();
    await pause(t);
    server.requests.clear();
    await backend.home('ru'); // keeps `backend` honest about the session before the test looks at requests
    server.requests.clear();
  }
}

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.tap(f);
  await pause(t);
}

Future<void> _pickAstana(WidgetTester t) async {
  await _tap(t, find.byKey(const ValueKey('city-astana')));
  await _tap(t, find.byKey(const Key('city-continue')));
}

Future<void> _openCatalog(WidgetTester t) => openCatalogTab(t);

void main() {
  testWidgets('a guest can choose a city; it survives a restart and every catalog request uses it', (t) async {
    final phone = _Phone();
    await phone.start(t);
    await _tap(t, find.text('Алматы'));
    await _pickAstana(t);
    expect(find.byKey(const Key('city-picker')), findsNothing);
    expect(find.text('Астана'), findsOneWidget);
    expect(phone.server.urls('/api/v1/me/profile/city'), isEmpty); // a guest has no profile to write

    await phone.start(t); // cold start
    expect(find.text('Астана'), findsOneWidget);
    await _openCatalog(t);
    expect(phone.server.urls('/api/v1/me/catalog/categories').last.queryParameters['city'], 'astana');
  });

  testWidgets("signing in shows the account's city, not the one chosen as a guest", (t) async {
    final phone = _Phone();
    await phone.start(t);
    await _tap(t, find.text('Алматы'));
    await _pickAstana(t);
    await nativeSignIn(t);
    await pause(t);
    await _tap(t, find.byKey(const Key('tab-home')));
    expect(find.text('Алматы'), findsOneWidget);
    await _openCatalog(t);
    for (final u in phone.server.urls('/api/v1/me/catalog/categories')) {
      expect(u.queryParameters['city'], isNot('astana'));
    }
  });

  testWidgets('a saved city is used even when Home cannot be reloaded', (t) async {
    final phone = _Phone();
    await phone.start(t);
    await nativeSignIn(t);
    await pause(t);
    await _tap(t, find.byKey(const Key('tab-home')));
    phone.server.homeDown = true;
    await _tap(t, find.text('Алматы'));
    await _pickAstana(t);
    expect(phone.server.profileCity, 'astana');
    phone.server.requests.clear();
    await _openCatalog(t);
    expect(phone.server.urls('/api/v1/me/catalog/categories').last.queryParameters['city'], 'astana');
  });

  testWidgets('changing the city inside search re-queries every tab with the new city', (t) async {
    final phone = _Phone();
    await phone.start(t);
    await nativeSignIn(t);
    await pause(t);
    await _openCatalog(t);
    await t.enterText(find.byKey(const Key('catalog-search')), 'кран');
    await pause(t);
    await t.testTextInput.receiveAction(TextInputAction.search);
    await pause(t);
    await _tap(t, find.byKey(const Key('search-tab-masters')));
    await _tap(t, find.byKey(const Key('search-city')));
    await _pickAstana(t);
    phone.server.requests.clear();
    await _tap(t, find.byKey(const Key('search-tab-services')));
    await _tap(t, find.byKey(const Key('search-tab-companies')));
    expect(phone.server.urls('/api/v1/me/catalog/services').map((u) => u.queryParameters['city']), ['astana']);
    expect(phone.server.urls('/api/v1/me/catalog/companies').map((u) => u.queryParameters['city']), ['astana']);
  });

  test('the plain service list asks for the profile city, and the default only without a profile', () async {
    var authorised = true;
    final server = _CityServer(() => authorised)..profileCity = 'astana';
    final backend = HttpBackend(baseUrl: 'https://x.test', send: (build) => server.handle(build()));
    await backend.listServices();
    server.profileCity = 'almaty'; // another account: nothing is remembered between calls
    await backend.listServices();
    authorised = false;
    await backend.listServices();
    expect(server.urls('/api/v1/services').map((u) => u.queryParameters['city']), ['astana', 'almaty', 'almaty']);
  });
}
