import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_chat/zangar_chat.dart';

import 'support/fake_chat.dart';

Future<ChatController> opened(FakeChatApi api, {ChatServices? chat}) async {
  final s = chat ?? services(api);
  final c = ChatController(api: api, cache: s.cache, bookingId: 'b1', name: 'Ерлан', orderNumber: 'Z-1');
  await c.open();
  await pumpEventQueue();
  return c;
}

void main() {
  test('an own message is shown at once and goes sending, sent, delivered, read', () async {
    final api = FakeChatApi()..sendGate = null;
    final c = await opened(api);
    expect(c.send('  Жду вас  '), isTrue);
    expect(c.statusOf(c.messages.single), OutgoingStatus.sending);
    expect(c.messages.single.body, 'Жду вас');
    await pumpEventQueue();
    expect(c.statusOf(c.messages.single), OutgoingStatus.sent);
    api.deliveredUpTo = 1;
    await c.refresh();
    expect(c.statusOf(c.messages.single), OutgoingStatus.delivered);
    api.readUpTo = 1;
    await c.refresh();
    expect(c.statusOf(c.messages.single), OutgoingStatus.read);
    expect(c.messages, hasLength(1));
  });

  test('markers do not apply to messages held with a previous specialist, also offline', () async {
    final values = <String, String>{};
    final api = FakeChatApi();
    api
      ..add('старому мастеру', author: ChatAuthor.consumer)
      ..add('новому мастеру', author: ChatAuthor.consumer)
      ..deliveredUpTo = 2
      ..readUpTo = 2
      ..markersFrom = 2;
    final c = await opened(api, chat: services(api, values: values));
    expect([for (final m in c.messages) c.statusOf(m)], [OutgoingStatus.sent, OutgoingStatus.read]);
    api.pageError = const ChatException(0, 'offline');
    final cached = await opened(api, chat: services(api, values: values));
    expect([for (final m in cached.messages) cached.statusOf(m)], [OutgoingStatus.sent, OutgoingStatus.read]);
  });

  test('empty, oversized and closed-chat messages are not sent', () async {
    final api = FakeChatApi();
    final c = await opened(api);
    expect(c.send('   '), isFalse);
    expect(c.send('а' * 1001), isFalse);
    api
      ..canPost = false
      ..closedReason = ChatClosedReason.completed;
    await c.refresh();
    expect(c.send('поздно'), isFalse);
    expect(api.attempts, isEmpty);
    expect(c.closedReason, ChatClosedReason.completed);
  });

  test('a lost answer is retried with the same clientMessageId and stored once', () async {
    final api = FakeChatApi()..loseNextAnswer = true;
    final c = await opened(api);
    c.send('Подъезд 2');
    await pumpEventQueue();
    expect(c.statusOf(c.messages.single), OutgoingStatus.failed);
    expect(c.offline, isTrue);
    c.retry(c.messages.single.key);
    await pumpEventQueue();
    expect(api.attempts, hasLength(2));
    expect(api.attempts.toSet(), hasLength(1));
    expect(api.stored, hasLength(1));
    expect(c.messages, hasLength(1));
    expect(c.statusOf(c.messages.single), OutgoingStatus.sent);
  });

  test('a catch-up that already holds the lost message does not duplicate it', () async {
    final api = FakeChatApi()..loseNextAnswer = true;
    final c = await opened(api);
    c.send('Подъезд 2');
    await pumpEventQueue();
    await c.refresh();
    expect(c.messages, hasLength(1));
    expect(c.messages.single.seq, 1);
  });

  test('messages are ordered by seq with unsent ones last; sends keep their order', () async {
    final api = FakeChatApi();
    api.add('первое');
    final c = await opened(api);
    api.sendError = const ChatException(0, 'offline');
    c.send('не ушло');
    await pumpEventQueue();
    api
      ..sendError = null
      ..add('второе');
    await c.refresh();
    expect([for (final m in c.messages) m.body], ['первое', 'второе', 'не ушло']);
    c
      ..send('a')
      ..send('b');
    await pumpEventQueue();
    expect([for (final m in api.stored) m.body], ['первое', 'второе', 'a', 'b']);
  });

  test('older pages load with before; catch-up after a gap loops on after while hasMore', () async {
    final api = FakeChatApi(pageSize: 2);
    for (var i = 1; i <= 5; i++) {
      api.add('m$i');
    }
    final c = await opened(api);
    expect([for (final m in c.messages) m.body], ['m4', 'm5']);
    expect(c.hasMore, isTrue);
    await c.loadOlder();
    expect(api.pages.last, (before: 4, after: null));
    await c.loadOlder();
    expect([for (final m in c.messages) m.body], ['m1', 'm2', 'm3', 'm4', 'm5']);
    expect(c.hasMore, isFalse);
    for (var i = 6; i <= 10; i++) {
      api.add('m$i');
    }
    api.pages.clear();
    await c.refresh();
    expect([for (final p in api.pages) p.after], [5, 7, 9]);
    expect([for (final m in c.messages) m.body], [for (var i = 1; i <= 10; i++) 'm$i']);
    expect(c.hasMore, isFalse, reason: 'hasMore of an after page is about newer messages');
  });

  test('delivered on fetch, read only while the chat is visible', () async {
    final api = FakeChatApi();
    api.add('Уже выезжаю');
    final c = await opened(api);
    expect(api.receiptCalls, [(delivered: 1, read: null)]);
    expect(c.unread, 1);
    c.setVisible(true);
    await pumpEventQueue();
    expect(api.receiptCalls.last, (delivered: null, read: 1));
    expect(c.unread, 0);
    final calls = api.receiptCalls.length;
    await c.refresh();
    await pumpEventQueue();
    expect(api.receiptCalls, hasLength(calls), reason: 'nothing new to report');
    c.setVisible(false);
    api.add('Скоро буду');
    await c.refresh();
    await pumpEventQueue();
    expect(api.receiptCalls.last, (delivered: 2, read: null));
    expect(c.unread, 1);
  });

  test('offline: the cached thread is readable and an unsent message survives a restart as failed', () async {
    final values = <String, String>{};
    final api = FakeChatApi();
    api.add('Уже выезжаю');
    final chat = services(api, values: values);
    final first = await opened(api, chat: chat);
    api.sendError = const ChatException(0, 'offline');
    first.send('Жду вас');
    await pumpEventQueue();
    first.dispose();

    api.pageError = const ChatException(0, 'offline');
    final second = await opened(api, chat: services(api, values: values));
    expect(second.phase, ChatPhase.ready);
    expect(second.offline, isTrue);
    expect([for (final m in second.messages) m.body], ['Уже выезжаю', 'Жду вас']);
    expect(second.statusOf(second.messages.last), OutgoingStatus.failed);

    api
      ..pageError = null
      ..sendError = null;
    await second.refresh();
    second.retry(second.messages.last.key);
    await pumpEventQueue();
    expect(api.attempts.toSet(), hasLength(1));
    expect(second.offline, isFalse);
  });

  test('404 drops the thread and its cache', () async {
    final values = <String, String>{};
    final api = FakeChatApi();
    api.add('секрет');
    final chat = services(api, values: values);
    final c = await opened(api, chat: chat);
    expect(values.keys, contains(ChatCache.threadKey('b1')));
    api.pageError = const ChatException(404, 'order_not_found');
    await c.refresh();
    await pumpEventQueue();
    expect(c.phase, ChatPhase.revoked);
    expect(c.messages, isEmpty);
    expect(values.keys, isNot(contains(ChatCache.threadKey('b1'))));
    expect(values.values.join(), isNot(contains('секрет')));
  });

  test('429 marks the message failed and raises a notice; chat_closed re-reads the state', () async {
    final api = FakeChatApi();
    final c = await opened(api);
    api.sendError = const ChatException(429, 'chat_rate_limited');
    c.send('раз');
    await pumpEventQueue();
    expect(c.notice, ChatNotice.rateLimited);
    expect(c.offline, isFalse);
    expect(c.statusOf(c.messages.single), OutgoingStatus.failed);
    api
      ..sendError = const ChatException(409, 'chat_closed')
      ..canPost = false
      ..closedReason = ChatClosedReason.cancelled;
    c.retry(c.messages.single.key);
    await pumpEventQueue();
    expect(c.canPost, isFalse);
    expect(c.closedReason, ChatClosedReason.cancelled);
  });

  test('a first load without network and without a copy fails, then reload succeeds', () async {
    final api = FakeChatApi()..pageError = const ChatException(0, 'offline');
    final c = await opened(api);
    expect(c.phase, ChatPhase.failed);
    api.pageError = null;
    await c.reload();
    expect(c.phase, ChatPhase.ready);
  });
}
