import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_app_lock/zangar_app_lock.dart';
import 'package:zangar_client/app.dart';
import 'package:zangar_client/auth/auth_controller.dart';
import 'package:zangar_client/checkout/scope.dart';
import 'package:zangar_client/marketing/deep_links.dart';
import 'package:zangar_client/service_details/service_details_screen.dart';
import 'package:zangar_client/verticals/vertical_module.dart';
import 'package:zangar_device/zangar_device.dart';
import 'package:zangar_identity/zangar_identity.dart';

import '../../../packages/zangar_app_lock/test/support/fakes.dart';

class _Browser implements AuthBrowser {
  @override
  Future<Uri?> authorize(Uri url, String scheme) async => null;
}

/// Home Services with three links; records what the app asked.
class _Links {
  final calls = <String>[];

  late final api = DeepLinkApi(
    baseUrl: 'https://home.test',
    send: (build) async {
      final request = build() as http.Request;
      calls.add('${request.method} ${request.url.path}${request.body.isEmpty ? '' : ' ${request.body}'}');
      return MockClient((r) async {
        if (r.method != 'GET') return http.Response('', 204);
        final (target, ref) = switch (r.url.pathSegments.last) {
          'go-service' => ('service', 's-1'),
          'go-category' => ('category', 'c-1'),
          'go-partner' => ('partner_signup', null),
          'go-future' => ('something_new', null),
          _ => (null, null),
        };
        if (target == null) return http.Response('{"code":"link_not_found"}', 404);
        return http.Response(
            jsonEncode({'code': r.url.pathSegments.last, 'target': target, 'targetRef': ref, 'vertical': 'home_services',
              'city': null, 'campaignId': null, 'utm': {'source': 'flyer', 'medium': 'qr'}}),
            200);
      }).send(request).then(http.Response.fromStream);
    },
  );

  int opens(String code) => calls.where((c) => c.startsWith('POST /api/v1/links/$code/events')).length;
}

void main() {
  test('only the link forms of this app are deep links', () {
    String? code(String uri, {String host = ''}) => deepLinkCode(Uri.parse(uri), scheme: 'zangar', linkHost: host);
    expect(code('zangar://l/spring-1'), 'spring-1');
    expect(code('zangar://l/spring-1?utm_source=flyer'), 'spring-1');
    expect(code('https://go.example.test/l/spring-1?utm_campaign=a%20b', host: 'go.example.test'), 'spring-1');
    for (final uri in [
      'zangar://callback?code=x', 'zangar://l/', 'zangar://l/a/b', 'zangar://l/A-1', 'zangar://l/ab%2Fc', 'zangar://l/ab',
      'zangar-business://l/spring-1', 'http://go.example.test/l/spring-1', 'https://other.test/l/spring-1',
      'https://go.example.test/client/orders/1',
    ]) {
      expect(code(uri, host: 'go.example.test'), isNull, reason: uri);
    }
    expect(code('https://go.example.test/l/spring-1'), isNull, reason: 'no host configured');
  });

  testWidgets('a guest follows links to real screens and each open is counted once', (t) async {
    final store = InMemoryStore();
    final session = IdentitySession(
      config: IdentityConfig.forApp(IdentityApp.client, issuer: 'https://idp.test/realms/zangar-dev'),
      store: store,
      browser: _Browser(),
      httpClient: MockClient((r) async => http.Response('{}', 503)),
    );
    final lock = AppLock(session: session, store: store, biometrics: FakeBiometrics());
    await t.runAsync(lock.start);
    final controller = AuthController(session: session, warmUp: IdentityWarmUp(probe: Uri.parse('https://idp.test/w')));
    final links = _Links();
    await t.pumpWidget(ZangarApp(controller: controller, lock: lock, links: links.api));
    Future<void> settle() async {
      for (var i = 0; i < 5; i++) {
        await t.pump(const Duration(milliseconds: 400));
      }
    }

    Future<void> follow(String code) async {
      await t.binding.handlePushRoute('zangar://l/$code');
      await settle();
    }

    // Arrives while the session is still being restored: kept until it is known.
    await follow('go-category');
    expect(links.calls, isEmpty);
    await t.runAsync(controller.bootstrap);
    await settle();
    expect(links.opens('go-category'), 1);
    expect(HomeNavigation.openCatalog.value, isNull, reason: 'the shell took the category');
    expect(find.byKey(const Key('category-screen')), findsOneWidget);
    expect(links.calls.where((c) => c.contains('/me/marketing/')), isEmpty, reason: 'a guest sends no attribution');

    await follow('go-service');
    expect(find.byType(ServiceDetailsScreen), findsOneWidget);
    expect(links.opens('go-service'), 1);

    await follow('go-partner');
    expect(find.textContaining('ZANGAR Business'), findsOneWidget);

    await follow('go-future');
    await follow('no-such-link');
    expect(find.byType(ServiceDetailsScreen), findsOneWidget, reason: 'unknown links move nothing');
    expect(links.opens('no-such-link'), 0);
    expect(t.takeException(), isNull);

    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(minutes: 2));
  });

  testWidgets('the source of a guest is reported once, after sign-in', (t) async {
    final links = _Links();
    final navigator = GlobalKey<NavigatorState>();
    var signedIn = false;
    final opener = DeepLinkOpener(api: links.api, navigator: navigator, verticals: VerticalRegistry(), signedIn: () => signedIn,
        leaveRootScreens: () {});
    await t.pumpWidget(MaterialApp(navigatorKey: navigator, home: const SizedBox()));
    await t.runAsync(() => opener.open('go-future'));
    expect(links.calls.where((c) => c.contains('/me/marketing/')), isEmpty);
    signedIn = true;
    opener.signedInNow();
    opener.signedInNow();
    await t.pump();
    expect(links.calls.where((c) => c.contains('/me/marketing/')),
        ['POST /api/v1/me/marketing/attribution {"source":"flyer","medium":"qr"}']);
  });
}
