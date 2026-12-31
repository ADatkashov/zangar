import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/booking/booking_transport.dart';
import 'package:zangar_client/shell/restrictions.dart';

import 'package:zangar_design/zangar_design.dart';

class _Fake implements RestrictionsApi {
  List<Restriction> items = const [Restriction(id: 'r1', note: 'Три отмены подряд', canAppeal: true)];
  final sent = <String>[];
  bool offline = false;

  @override
  Future<List<Restriction>> restrictions() async => items;

  @override
  Future<void> appeal(String id, String message) async {
    if (offline) throw Exception('offline');
    sent.add('$id:$message');
    items = const [Restriction(id: 'r1', appealStatus: 'pending')];
  }
}

void main() {
  test('only the restrictions in force on the customer side are kept; an appeal posts the message', () async {
    final seen = <http.Request>[];
    final api = HttpRestrictions(BookingTransport('https://api.test', (build) async {
      final req = build() as http.Request;
      seen.add(req);
      return http.Response(
        jsonEncode(req.method == 'GET'
            ? [
                {'id': 'a', 'subjectType': 'client', 'canAppeal': true},
                {'id': 'lifted', 'subjectType': 'client', 'liftedAt': '2026-12-01T00:00:00Z'},
                {'id': 'over', 'subjectType': 'client', 'expiresAt': '2020-01-01T00:00:00Z'},
                {'id': 'pro', 'subjectType': 'specialist'},
              ]
            : {'id': 'a'}),
        req.method == 'GET' ? 200 : 201,
      );
    }, const Duration(seconds: 1)));
    expect([for (final r in await api.restrictions()) r.id], ['a']);
    await api.appeal('a', 'why');
    expect(seen.last.url.path, '/api/v1/me/restrictions/a/appeal');
    expect(jsonDecode(seen.last.body), {'message': 'why'});
  });

  testWidgets('the card offers an appeal once; a failed send keeps the text', (t) async {
    final api = _Fake()..offline = true;
    await t.pumpWidget(MaterialApp(
      theme: zangarLightTheme(),
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(body: ZHomeScale(unit: 0.5, child: RestrictionSection(api: api))),
    ));
    await t.pumpAndSettle();
    expect(find.text('Три отмены подряд'), findsOneWidget);
    await t.tap(find.byKey(const Key('restriction-appeal-r1')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('appeal-text')), 'Ошибка');
    await t.pump();
    await t.tap(find.byKey(const Key('appeal-send')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('appeal-failed')), findsOneWidget);
    api.offline = false;
    await t.tap(find.byKey(const Key('appeal-send')));
    await t.pumpAndSettle();
    expect(api.sent, ['r1:Ошибка']);
    expect(find.byKey(const Key('restriction-appeal-r1')), findsNothing);
    expect(find.text('Обжалование на рассмотрении'), findsOneWidget);
  });
}
