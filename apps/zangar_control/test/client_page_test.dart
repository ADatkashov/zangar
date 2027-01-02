import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/catalog/catalog_api.dart';
import 'package:zangar_control/ui/clients_screen.dart';
import 'package:zangar_design/zangar_design.dart';

http.Response page(String id) => http.Response(
  jsonEncode({
    'total': 999,
    'active': 655,
    'recent': 45,
    'matched': 11,
    'items': [
      {'subject': id, 'orders': 1},
    ],
  }),
  200,
);

void main() {
  testWidgets(
    'directory sends filters to the server and ignores stale search results',
    (t) async {
      final calls = <Uri>[];
      final slow = Completer<http.Response>();
      final api = HttpCatalogApi(
        baseUrl: 'https://home.invalid',
        send: (build) async {
          final url = build().url;
          calls.add(url);
          final q = url.queryParameters['q'];
          if (q == 'old') return slow.future;
          if (q == 'denied') return http.Response('{"code":"forbidden"}', 403);
          return page(
            url.queryParameters['offset'] == '10'
                ? 'second'
                : q == null
                ? 'initial'
                : 'latest',
          );
        },
      );
      await t.pumpWidget(
        MaterialApp(
          theme: zangarLightTheme(),
          home: ClientsScreen(api: api),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('clients-filters-toggle')));
      await t.pumpAndSettle();
      expect(find.text('999'), findsOneWidget);
      expect(find.byKey(const Key('client-initial')), findsOneWidget);
      await t.tap(find.byKey(const Key('clients-next')));
      await t.pumpAndSettle();
      expect(calls.last.queryParameters['offset'], '10');
      expect(find.byKey(const Key('client-second')), findsOneWidget);
      Future<void> search(String term) async {
        await t.enterText(find.byKey(const Key('clients-search')), term);
        await t.pump(const Duration(milliseconds: 350));
        await t.pump();
      }

      await search('old');
      await search('А & Б');
      slow.complete(page('obsolete'));
      await t.pumpAndSettle();
      expect(calls.last.queryParameters['q'], 'А & Б');
      expect(calls.last.queryParameters['offset'], '0');
      expect(find.byKey(const Key('client-latest')), findsOneWidget);
      expect(find.byKey(const Key('client-obsolete')), findsNothing);
      await search('denied');
      await t.pumpAndSettle();
      expect(find.byKey(const Key('forbidden')), findsOneWidget);
      expect(find.text('999'), findsNothing);
      expect(
        calls.every((url) => url.path == '/api/v1/control/clients/page'),
        isTrue,
      );
    },
  );
}
