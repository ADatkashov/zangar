import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_push/zangar_push.dart';

class _T implements PushTransport {
  @override
  Future<void> initialize() async {}
  @override
  Future<bool> hasPermission() async => allowed;
  bool allowed = true;
  int prompts = 0;
  @override
  Future<bool> requestPermission() async {
    prompts++;
    return allowed = true;
  }
  @override
  Future<String?> token() async => 'tok-aaaaaaaaaaaaaaaaaaaaaaaa';
  @override
  Stream<String> get tokenRefreshes => const Stream.empty();
  @override
  Stream<PushMessage> get foreground => const Stream.empty();
  @override
  Stream<PushMessage> get opened => const Stream.empty();
  @override
  Future<PushMessage?> launchMessage() async => null;
  @override
  Future<void> showForeground(PushMessage m) async {}
  @override
  Future<void> deleteToken() async {}
}

PushService service(Map<String, dynamic> server, List<Map<String, dynamic>> puts, {bool failPut = false, bool failGet = false}) {
  return PushService(
    app: PushApp.client,
    transport: _T(),
    api: PushApi(
      baseUrl: 'https://api.test',
      send: (build) async {
        final r = build() as http.Request;
        if (r.method == 'GET') {
          if (failGet) return http.Response('x', 500);
          return http.Response(jsonEncode(server), 200);
        }
        puts.add(jsonDecode(r.body) as Map<String, dynamic>);
        if (failPut) return http.Response('x', 500);
        server.addAll(puts.last);
        return http.Response(jsonEncode(server), 200);
      },
    ),
    storage: MemoryPushStorage(),
    locale: () => 'ru',
  );
}

Widget host(PushService s, String lang, {Brightness brightness = Brightness.light}) => MaterialApp(
      theme: ThemeData(brightness: brightness, useMaterial3: true),
      home: PushSettingsScreen(service: s, languageCode: lang),
    );

void main() {
  for (final lang in ['ru', 'kk', 'en']) {
    testWidgets('device opt-in requires a tap in $lang', (tester) async {
      final s = service({'pushEnabled': true}, []);
      final t = s.transport as _T;
      t.allowed = false;
      addTearDown(s.dispose);
      await tester.runAsync(() async {
        await s.start();
        await s.signedIn();
      });
      expect(s.status, PushStatus.permissionDenied);
      await tester.pumpWidget(host(s, lang, brightness: Brightness.dark));
      await tester.pumpAndSettle();
      expect(t.prompts, 0);
      final action = find.byKey(const Key('push-device-enable'));
      await tester.tap(action);
      await tester.pumpAndSettle();
      expect(t.prompts, 1);
      expect(action, findsNothing);
      expect(s.status, PushStatus.registered);
    }, timeout: const Timeout(Duration(seconds: 30)));
  }

  testWidgets('loads the stored settings and saves only the changed field', (tester) async {
    final puts = <Map<String, dynamic>>[];
    final server = <String, dynamic>{'pushEnabled': true, 'hideDetails': false, 'ordersEnabled': true, 'remindersEnabled': true, 'supportEnabled': true};
    await tester.pumpWidget(host(service(server, puts), 'ru'));
    await tester.pumpAndSettle();
    expect(find.text('Уведомления'), findsOneWidget);
    expect(tester.widget<SwitchListTile>(find.byKey(const Key('push-switch-hide'))).value, isFalse);
    await tester.tap(find.byKey(const Key('push-switch-hide')));
    await tester.pumpAndSettle();
    expect(puts.single, {'hideDetails': true});
    expect(tester.widget<SwitchListTile>(find.byKey(const Key('push-switch-hide'))).value, isTrue);
  });

  testWidgets('restores after sign-in: the screen shows what the server stored', (tester) async {
    final server = {'pushEnabled': true, 'hideDetails': true, 'ordersEnabled': false, 'remindersEnabled': true, 'supportEnabled': true};
    await tester.pumpWidget(host(service(server, []), 'en'));
    await tester.pumpAndSettle();
    expect(find.text('Notifications'), findsOneWidget);
    expect(tester.widget<SwitchListTile>(find.byKey(const Key('push-switch-hide'))).value, isTrue);
    expect(tester.widget<SwitchListTile>(find.byKey(const Key('push-switch-orders'))).value, isFalse);
  });

  testWidgets('master switch off disables the category and privacy switches', (tester) async {
    final server = {'pushEnabled': false};
    await tester.pumpWidget(host(service(server, []), 'kk'));
    await tester.pumpAndSettle();
    expect(find.text('Хабарландырулар'), findsOneWidget);
    for (final k in ['orders', 'reminders', 'support', 'hide']) {
      expect(tester.widget<SwitchListTile>(find.byKey(Key('push-switch-$k'))).onChanged, isNull, reason: k);
    }
  });

  testWidgets('a failed save returns the switch to the server value and says so', (tester) async {
    final server = {'pushEnabled': true};
    await tester.pumpWidget(host(service(server, [], failPut: true), 'ru'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('push-switch-orders')));
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(find.byKey(const Key('push-switch-orders'))).value, isTrue);
    expect(find.byKey(const Key('push-settings-save-failed')), findsOneWidget);
  });

  testWidgets('a failed load offers retry; dark theme renders', (tester) async {
    await tester.pumpWidget(host(service({}, [], failGet: true), 'ru', brightness: Brightness.dark));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('push-settings-failed')), findsOneWidget);
    expect(find.text('Повторить'), findsOneWidget);
  });
}
