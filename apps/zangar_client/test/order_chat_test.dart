import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_chat/zangar_chat.dart';
import 'package:zangar_client/booking/models.dart';
import 'package:zangar_push/zangar_push.dart';

import '../../../packages/zangar_chat/test/support/fake_chat_api.dart';
import 'booking_test.dart' show FakeBackend, electrician, pause, signedIn;
import 'orders_fakes.dart';
import 'orders_test.dart' show tapKey;

class _Transport implements PushTransport {
  @override
  Future<void> initialize() async {}
  @override
  Future<bool> hasPermission() async => false;
  @override
  Future<bool> requestPermission() async => false;
  @override
  Future<String?> token() async => null;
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

const _tap = PushMessage(eventId: 'e1', action: 'order_message', bookingId: 'a1', app: 'client');

PushService _push() => PushService(
  app: PushApp.client,
  transport: _Transport(),
  api: PushApi(baseUrl: 'https://api.test', send: (_) async => throw UnimplementedError()),
  storage: MemoryPushStorage(),
  locale: () => 'ru',
  enabled: false,
);

void main() {
  late FakeChatApi api;
  late Map<String, String> saved;
  late ChatServices chat;
  late PushService push;

  Future<void> boot(WidgetTester t, {BookingStatus status = BookingStatus.enRoute}) async {
    api = FakeChatApi()..add('Уже выезжаю');
    saved = {};
    chat = ChatServices(
      api: api,
      cache: ChatCache(store: ChatStore.memory(saved), account: () => 'user-1'),
    );
    push = _push();
    await signedIn(
      t,
      FakeBackend(services: [electrician]),
      openServices: false,
      orders: FakeOrdersApi([FakeOrder('a1', number: 'ZG-1', status: status, master: 'Ерлан С.')]),
      chat: chat,
      push: push,
    );
  }

  Future<void> openOrder(WidgetTester t) async {
    await t.tap(find.byKey(const Key('tab-requests')));
    await pause(t);
    await t.tap(find.byKey(const Key('order-card-a1')));
    await pause(t);
  }

  Future<void> back(WidgetTester t) async {
    await t.binding.handlePopRoute();
    await pause(t);
  }

  testWidgets('the order screen offers the chat with the unread count and opens it', (t) async {
    await boot(t);
    await openOrder(t);
    await t.ensureVisible(find.byKey(const Key('chat-entry')));
    await pause(t);
    expect(find.text('Ерлан С.'), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('chat-entry')), matching: find.text('Чат')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('chat-entry')), matching: find.text('1')), findsOneWidget);
    await t.tap(find.byKey(const Key('chat-entry')));
    await pause(t);
    expect(find.byKey(const Key('order-chat')), findsOneWidget);
    expect(find.text('Уже выезжаю'), findsOneWidget);
    expect(find.text('Заказ №ZG-1'), findsOneWidget);
    expect(api.myReadSeq, 1);
    expect(push.suppressForeground!(_tap), isTrue);
    await back(t);
    expect(push.suppressForeground!(_tap), isFalse);
    expect(find.descendant(of: find.byKey(const Key('chat-entry')), matching: find.text('1')), findsNothing);
  });

  testWidgets('«Связаться с мастером» opens the same chat, not a support request', (t) async {
    await boot(t);
    await openOrder(t);
    await t.tap(find.byKey(const Key('history-contact')));
    await pause(t);
    expect(find.byKey(const Key('order-chat')), findsOneWidget);
    expect(find.byKey(const Key('contact-text')), findsNothing);
  });

  testWidgets('a message push opens the chat above its order, once; Back leads to the order', (t) async {
    await boot(t);
    push.onOpen!(_tap);
    await pause(t);
    expect(find.byKey(const Key('order-chat')), findsOneWidget);
    expect(find.text('Ерлан С.'), findsOneWidget);
    push.onOpen!(_tap);
    await pause(t);
    await back(t);
    expect(find.byKey(const Key('order-chat')), findsNothing);
    expect(find.byKey(const Key('chat-entry'), skipOffstage: false), findsOneWidget);
  });

  testWidgets('a finished order with chat history names the master once', (t) async {
    await boot(t, status: BookingStatus.completed);
    api
      ..canPost = false
      ..closedReason = ChatClosedReason.completed;
    await t.tap(find.byKey(const Key('tab-requests')));
    await pause(t);
    await tapKey(t, 'orders-tab-completed');
    await tapKey(t, 'order-card-a1');
    expect(find.byKey(const Key('chat-entry')), findsOneWidget);
    expect(find.text('Ерлан С.'), findsOneWidget);
  });

  testWidgets('a foreground message refreshes the badge; sign-out removes the saved copy', (t) async {
    await boot(t);
    await openOrder(t);
    await t.ensureVisible(find.byKey(const Key('chat-entry')));
    await pause(t);
    await t.tap(find.byKey(const Key('chat-entry')));
    await pause(t);
    await back(t);
    api.add('Я на месте');
    push.onForeground!(_tap);
    await pause(t);
    expect(find.descendant(of: find.byKey(const Key('chat-entry')), matching: find.text('1')), findsOneWidget);
    expect(saved.values.join(), contains('Уже выезжаю'));
    await back(t);
    await t.tap(find.byKey(const Key('tab-profile')));
    await pause(t);
    for (final key in ['menu-settings', 'settings-logout', 'logout-confirm']) {
      await t.ensureVisible(find.byKey(Key(key)));
      await pause(t);
      await t.tap(find.byKey(Key(key)));
      await pause(t);
    }
    expect(saved, isEmpty);
  });
}
