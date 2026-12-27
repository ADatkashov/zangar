import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_chat/zangar_chat.dart';

CachedThread thread(int messages) => CachedThread(
  name: 'Ерлан',
  orderNumber: 'Z-1',
  page: ChatPage(
    messages: [
      for (var i = 1; i <= messages; i++)
        ChatMessage(id: '$i', clientMessageId: 'c$i', seq: i, author: ChatAuthor.consumer, body: 'm$i', createdAt: DateTime(2026, 12, 27, 9)),
    ],
  ),
);

void main() {
  test('the cache is bounded in messages and threads', () async {
    final values = <String, String>{};
    final cache = ChatCache(store: ChatStore.memory(values), account: () => 'u1', maxThreads: 2, maxMessages: 3);
    for (final id in ['a', 'b', 'c']) {
      await cache.write(id, thread(5));
    }
    expect(await cache.read('a'), isNull);
    expect(values, isNot(contains(ChatCache.threadKey('a'))));
    final kept = (await cache.read('c'))!.page;
    expect([for (final m in kept.messages) m.seq], [3, 4, 5]);
    expect(kept.hasMore, isTrue);
  });

  test('another account or no account reads nothing and wipes the previous one', () async {
    final values = <String, String>{};
    String? who = 'u1';
    final cache = ChatCache(store: ChatStore.memory(values), account: () => who);
    await cache.write('a', thread(1));
    who = null;
    expect(await cache.read('a'), isNull);
    who = 'u2';
    expect(await cache.read('a'), isNull);
    expect(values, isNot(contains(ChatCache.threadKey('a'))));
  });

  test('clear removes every thread, also after the session is gone', () async {
    final values = <String, String>{};
    String? who = 'u1';
    final cache = ChatCache(store: ChatStore.memory(values), account: () => who);
    await cache.write('a', thread(1));
    await cache.write('b', thread(1));
    who = null;
    await cache.clear();
    expect(values, isEmpty);
  });

  test('a broken store means no offline copy, not an error', () async {
    Future<Never> broken([Object? a, Object? b]) async => throw StateError('keystore');
    final cache = ChatCache(store: ChatStore(read: broken, write: broken, delete: broken), account: () => 'u1');
    await cache.write('a', thread(1));
    expect(await cache.read('a'), isNull);
    await cache.clear();
  });

  group('HTTP', () {
    Future<(HttpChatApi, List<http.Request>)> api(ChatSide side, int status, Object? body) async {
      final seen = <http.Request>[];
      final api = HttpChatApi(
        baseUrl: 'https://api.test',
        side: side,
        transport: (build) async {
          seen.add(build() as http.Request);
          return http.Response.bytes(body == null ? [] : utf8.encode(jsonEncode(body)), status);
        },
      );
      return (api, seen);
    }

    const wire = {
      'id': 'i1',
      'clientMessageId': 'c1',
      'seq': 7,
      'authorRole': 'specialist',
      'body': 'Я на месте',
      'createdAt': '2026-12-27T14:05:00+05:00',
    };

    test('each side uses its own paths', () async {
      final (client, a) = await api(ChatSide.client, 200, {'messages': [wire], 'hasMore': true, 'canPost': false, 'closedReason': 'no_specialist', 'unread': 1, 'deliveredUpTo': 3, 'readUpTo': 2, 'markersFrom': 5, 'myReadSeq': 1});
      final page = await client.page('o1', before: 9);
      expect(a.single.url.toString(), 'https://api.test/api/v1/booking-requests/o1/chat?before=9');
      expect(page.closedReason, ChatClosedReason.noSpecialist);
      expect(page.messages.single.createdAt, DateTime(2026, 12, 27, 14, 5));
      expect([page.hasMore, page.unread, page.deliveredUpTo, page.readUpTo, page.markersFrom, page.myReadSeq], [true, 1, 3, 2, 5, 1]);

      final (pro, b) = await api(ChatSide.specialist, 201, wire);
      await pro.send('j1', clientMessageId: 'c1', body: 'Я на месте');
      expect('${b.single.method} ${b.single.url.path}', 'POST /api/v1/pro/jobs/j1/chat/messages');
      expect(jsonDecode(b.single.body), {'clientMessageId': 'c1', 'body': 'Я на месте'});

      final (receipts, c) = await api(ChatSide.specialist, 204, null);
      await receipts.receipts('j1', read: 4);
      expect('${c.single.method} ${c.single.url.path}', 'PUT /api/v1/pro/jobs/j1/chat/receipts');
      expect(jsonDecode(c.single.body), {'read': 4});
    });

    test('problem codes and a dead network become ChatException', () async {
      final (limited, _) = await api(ChatSide.client, 429, {'code': 'chat_rate_limited'});
      await expectLater(limited.page('o1'), throwsA(isA<ChatException>().having((e) => e.rateLimited, 'rateLimited', isTrue)));
      final (gone, _) = await api(ChatSide.client, 404, {'code': 'order_not_found'});
      await expectLater(gone.page('o1'), throwsA(isA<ChatException>().having((e) => e.revoked, 'revoked', isTrue)));
      final offline = HttpChatApi(baseUrl: 'https://api.test', side: ChatSide.client, transport: (_) async => throw http.ClientException('down'));
      await expectLater(offline.page('o1'), throwsA(isA<ChatException>().having((e) => e.offline, 'offline', isTrue)));
    });
  });

  test('every text exists in the three languages', () {
    final ru = ChatStrings.tables['ru']!.keys.toSet();
    expect(ChatStrings.tables['kk']!.keys.toSet(), ru);
    expect(ChatStrings.tables['en']!.keys.toSet(), ru);
  });
}
