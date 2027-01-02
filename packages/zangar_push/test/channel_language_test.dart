import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_push/zangar_push.dart';

class _Transport implements LocalizedPushTransport {
  final languages = <String>[];
  int inits = 0;
  @override
  Future<void> setLanguage(String language) async => languages.add(language);
  @override
  Future<void> initialize() async => inits++;
  @override
  Future<bool> hasPermission() async => true;
  @override
  Future<bool> requestPermission() async => true;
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
  Future<void> showForeground(PushMessage message) async {}
  @override
  Future<void> deleteToken() async {}
}

void main() {
  test('every language names every channel the backend targets, with the same ids', () {
    const names = {
      'ru': ['Заказы', 'Напоминания', 'Поддержка', 'Акции и новости'],
      'kk': ['Тапсырыстар', 'Еске салулар', 'Қолдау', 'Акциялар мен жаңалықтар'],
      'en': ['Orders', 'Reminders', 'Support', 'Offers and news'],
    };
    for (final MapEntry(key: language, value: expected) in names.entries) {
      final channels = pushChannelNames(language);
      expect(channels.keys, [pushChannelId, pushChannelOrders, pushChannelReminders, pushChannelSupport, pushChannelMarketing]);
      expect(channels.values.skip(1), expected);
      expect(foregroundDetails(pushChannelOrders, language).android!.channelName, expected.first);
    }
    expect(pushChannelNames('de'), pushChannelNames('ru'));
  });

  testWidgets('the app language is the chosen one, else the phone one, else Russian', (tester) async {
    tester.platformDispatcher.localeTestValue = const Locale('kk', 'KZ');
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);
    expect(appLanguage(null), 'kk');
    expect(appLanguage('en'), 'en');
    tester.platformDispatcher.localeTestValue = const Locale('de');
    expect(appLanguage(null), 'ru');
  });

  test('a language change renames the channels and registers the new language, once', () async {
    final transport = _Transport();
    final sent = <String>[];
    var language = 'ru';
    final service = PushService(
      app: PushApp.client,
      transport: transport,
      storage: MemoryPushStorage(),
      locale: () => language,
      api: PushApi(
        baseUrl: 'https://api.test',
        send: (build) async {
          sent.add((jsonDecode((build() as http.Request).body) as Map<String, dynamic>)['locale'] as String);
          return http.Response('', 204);
        },
      ),
    );
    await service.start();
    await service.signedIn();
    await service.languageChanged(); // e.g. a theme change: nothing to do
    expect(transport.languages, ['ru']);
    expect(sent, ['ru']);

    language = 'kk';
    await service.languageChanged();
    expect(transport.languages, ['ru', 'kk']);
    expect(sent, ['ru', 'kk']);

    language = 'en'; // the phone language changed while the app was in the background
    await service.resume();
    expect(transport.languages, ['ru', 'kk', 'en']);
    expect(sent, ['ru', 'kk', 'en']);
    expect(transport.inits, 1);
  });

  test('a language changed while registering is sent afterwards', () async {
    final sent = <String>[];
    final gate = Completer<void>();
    var language = 'ru';
    final service = PushService(
      app: PushApp.client,
      transport: _Transport(),
      storage: MemoryPushStorage(),
      locale: () => language,
      api: PushApi(
        baseUrl: 'https://api.test',
        send: (build) async {
          sent.add((jsonDecode((build() as http.Request).body) as Map<String, dynamic>)['locale'] as String);
          await gate.future;
          return http.Response('', 204);
        },
      ),
    );
    await service.start();
    final signingIn = service.signedIn();
    await pumpEventQueue();
    language = 'en';
    await service.languageChanged();
    gate.complete();
    await signingIn;
    await pumpEventQueue();
    expect(sent, ['ru', 'en']);
  });
}
