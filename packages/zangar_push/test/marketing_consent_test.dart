import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_push/zangar_push.dart';

/// In-memory stand-in for the consent endpoint.
class _Server {
  final calls = <String>[];
  final bodies = <Map<String, dynamic>>[];
  final stored = <String, Object>{'push': false, 'sms': false, 'email': false, 'quietStartMinute': 1260, 'quietEndMinute': 540, 'maxPerWeek': 3};
  int status = 200;

  MarketingConsentApi api() => MarketingConsentApi(PushApi(
        baseUrl: 'https://test.invalid',
        send: (build) async {
          final r = build() as http.Request;
          calls.add('${r.method} ${r.url.path}');
          if (r.method == 'PUT') bodies.add(jsonDecode(r.body) as Map<String, dynamic>);
          if (status == 200 && r.method == 'PUT') stored.addAll({...bodies.last}..remove('membership'));
          return http.Response(jsonEncode(stored), status);
        },
      ));
}

Future<void> _pump(WidgetTester t, _Server server, PushApp app, {String lang = 'ru'}) async {
  await t.pumpWidget(MaterialApp(home: AccountMarketingScreen(app: app, api: server.api(), languageCode: lang)));
  await t.pumpAndSettle();
}

void main() {
  test('a marketing payload as the server sends it can be opened and names its campaign, for every audience', () {
    for (final app in ['client', 'pro', 'business']) {
      final m = PushMessage.fromData({'app': app, 'domain': 'marketing', 'action': 'campaign', 'campaignId': 'c-1', 'eventId': 'campaign:c-1'})!;
      expect(m.domain, marketingPushDomain);
      expect(m.campaignId, 'c-1');
      // The foreground notification carries the data as its tap payload.
      expect(PushMessage.fromData(m.toData())!.campaignId, 'c-1');
    }
  });

  testWidgets('off by default; switching on and off saves on the audience endpoint', (t) async {
    final server = _Server();
    await _pump(t, server, PushApp.pro);
    final toggle = find.byKey(const Key('marketing-push-switch'));
    expect(t.widget<SwitchListTile>(toggle).value, isFalse);
    expect(find.byKey(const Key('marketing-cap-value')), findsNothing);
    await t.tap(toggle);
    await t.pumpAndSettle();
    expect(t.widget<SwitchListTile>(toggle).value, isTrue);
    await t.tap(find.byKey(const Key('marketing-cap-less')));
    await t.pumpAndSettle();
    expect(server.stored['maxPerWeek'], 2);
    await t.tap(toggle);
    await t.pumpAndSettle();
    expect(server.stored['push'], isFalse);
    expect(server.calls.toSet(), {'GET /api/v1/pro/marketing/consent', 'PUT /api/v1/pro/marketing/consent'});
  });

  testWidgets('business endpoint; a failed load retries and a failed save keeps the stored value', (t) async {
    final server = _Server()..status = 503;
    await _pump(t, server, PushApp.business, lang: 'en');
    expect(find.byKey(const Key('marketing-consent-error')), findsOneWidget);
    server.status = 200;
    await t.tap(find.byKey(const Key('marketing-consent-retry')));
    await t.pumpAndSettle();
    server.status = 503;
    await t.tap(find.byKey(const Key('marketing-push-switch')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('marketing-consent-save-failed')), findsOneWidget);
    expect(t.widget<SwitchListTile>(find.byKey(const Key('marketing-push-switch'))).value, isFalse);
    expect(server.calls.first, 'GET /api/v1/partner/marketing/consent');
  });

  testWidgets('a workspace of another direction sends it only with consent, then asks for this phone to be registered', (t) async {
    final server = _Server();
    var registered = 0;
    var reachable = true;
    Widget screen() => MaterialApp(
        home: AccountMarketingScreen(
            key: UniqueKey(),
            app: PushApp.pro,
            api: server.api(),
            languageCode: 'ru',
            membership: () async => reachable ? const MarketingMembership('beauty', 'almaty') : throw StateError('offline'),
            onMember: () async => registered++));
    await t.pumpWidget(screen());
    await t.pumpAndSettle();
    expect(server.bodies, isEmpty, reason: 'no consent, nothing about the work is sent');
    final toggle = find.byKey(const Key('marketing-push-switch'));
    await t.tap(toggle);
    await t.pumpAndSettle();
    expect(server.bodies.single, {'push': true, 'membership': {'direction': 'beauty', 'city': 'almaty'}});
    expect(registered, 1);

    await t.pumpWidget(screen());
    await t.pumpAndSettle();
    expect(server.bodies.last, {'membership': {'direction': 'beauty', 'city': 'almaty'}}, reason: 'consent already on');
    expect(registered, 2);

    await t.tap(toggle);
    await t.pumpAndSettle();
    expect(server.bodies.last, {'push': false});

    reachable = false;
    await t.tap(toggle);
    await t.pumpAndSettle();
    expect(server.bodies.last, {'push': true}, reason: 'the consent does not wait for the other backend');
    expect(registered, 2);
  });
}
