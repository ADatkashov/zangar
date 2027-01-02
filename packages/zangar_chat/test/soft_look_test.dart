// The opt-in V3.1 Client look; screen_test.dart keeps the default one.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_chat/zangar_chat.dart';
import 'package:zangar_design/zangar_design.dart';

import 'support/fake_chat.dart';

DateTime todayAt(int minute) {
  final now = CityTime.now();
  return DateTime(now.year, now.month, now.day, 9, minute);
}

Future<void> type(WidgetTester t, String text) async {
  await t.enterText(find.byKey(const Key('chat-input')), text);
  await t.pump();
  await t.tap(find.byKey(const Key('chat-send')));
  await settle(t);
}

void main() {
  testWidgets('name in the header, the order line below it, a short thread starts at the top', (t) async {
    final api = FakeChatApi()..deliveredUpTo = 2;
    api
      ..add('Здравствуйте', at: todayAt(5))
      ..add('Жду вас', author: ChatAuthor.consumer, at: todayAt(7))
      ..readUpTo = 2;
    await pumpApp(t, services(api), chatScreen(services(api)), soft: true);
    expect(t.widget<Text>(find.byKey(const Key('chat-title'))).data, 'Ерлан Сагынов');
    expect(find.text('Заказ №Z-1024'), findsOneWidget);
    expect(find.textContaining('Мастер в пути'), findsNothing);
    expect(find.text('09:07 · Прочитано'), findsOneWidget);
    expect(t.widget<ZV31ChatBubble>(find.byType(ZV31ChatBubble).first).style, ZV31BubbleStyle.soft);
    expect(t.getTopLeft(find.text('Сегодня')).dy, lessThan(120));
    final first = t.getTopLeft(find.text('Здравствуйте')).dy;

    api.add('Скоро буду', at: todayAt(9));
    final chat = t.widget<ChatScreen>(find.byType(ChatScreen)).services;
    chat.poke();
    await settle(t);
    expect(find.text('Скоро буду').hitTestable(), findsOneWidget);
    expect(t.getTopLeft(find.text('Здравствуйте')).dy, first, reason: 'nothing jumps when a message arrives');
  });

  testWidgets('a failed message says so inside its bubble and is tapped to retry', (t) async {
    final api = FakeChatApi()..sendError = const ChatException(0, 'offline');
    await pumpApp(t, services(api), chatScreen(services(api)), soft: true);
    expect(t.widget<IconButton>(find.byKey(const Key('chat-send'))).onPressed, isNull);
    await type(t, 'Подъезд 2');
    final retry = find.byKey(const Key('chat-retry'));
    expect(find.descendant(of: retry, matching: find.text('Не отправлено. Нажмите, чтобы повторить.')), findsOneWidget);
    api.sendError = null;
    await t.tap(retry);
    await settle(t);
    expect(find.textContaining('Отправлено'), findsOneWidget);
    expect(retry, findsNothing);
    await t.tap(find.byKey(const Key('chat-quick-0')));
    await settle(t);
    expect(api.stored.last.body, 'Жду вас');
  });

  testWidgets('the counter appears near the limit; a closed chat has the short footer', (t) async {
    final api = FakeChatApi();
    api.add('История');
    final chat = services(api);
    await pumpApp(t, chat, chatScreen(chat), soft: true);
    await t.enterText(find.byKey(const Key('chat-input')), 'а' * 950);
    await t.pump();
    expect(find.text('950/1000'), findsOneWidget);
    api
      ..canPost = false
      ..closedReason = ChatClosedReason.completed;
    chat.poke();
    await settle(t);
    expect(find.byKey(const Key('chat-closed')), findsOneWidget);
    expect(find.text('Заказ завершён. Только для чтения'), findsOneWidget);
    expect(find.byKey(const Key('chat-input')), findsNothing);
  });

  testWidgets('a long thread still opens at the newest message and loads older pages', (t) async {
    final api = FakeChatApi(pageSize: 20);
    for (var i = 1; i <= 45; i++) {
      api.add('сообщение $i', at: todayAt(i));
    }
    await pumpApp(t, services(api), chatScreen(services(api)), soft: true);
    expect(find.text('сообщение 45').hitTestable(), findsOneWidget);
    for (var i = 0; i < 12; i++) {
      await t.drag(find.byKey(const Key('chat-messages')), const Offset(0, 600));
      await settle(t);
    }
    expect(find.text('сообщение 1'), findsOneWidget);
  });

  testWidgets('the order row is flat, counts unread and gives way to the fallback', (t) async {
    const order = Scaffold(
      body: ChatEntry(
        bookingId: 'b1',
        header: ChatHeader(name: 'Ерлан Сагынов'),
        subtitle: 'Сантехник',
        fallback: Text('обычная строка'),
      ),
    );
    final api = FakeChatApi();
    api.add('Уже выезжаю');
    await pumpApp(t, services(api), order, soft: true);
    final entry = find.byKey(const Key('chat-entry'));
    expect(entry, findsOneWidget);
    expect(find.text('Чат'), findsOneWidget);
    expect(find.text('Сантехник'), findsOneWidget);
    expect(find.descendant(of: entry, matching: find.text('1')), findsOneWidget);
    expect(find.text('обычная строка'), findsNothing);
    await t.tap(entry);
    await settle(t);
    expect(find.byKey(const Key('order-chat')), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    final closed = FakeChatApi()..canPost = false;
    await pumpApp(t, services(closed), order, soft: true);
    expect(entry, findsNothing);
    expect(find.text('обычная строка'), findsOneWidget);
  });

  testWidgets('RU, KK and EN, light and dark, on a narrow phone with large text', (t) async {
    for (final lang in ['ru', 'kk', 'en']) {
      for (final brightness in Brightness.values) {
        final api = FakeChatApi()..sendError = const ChatException(0, 'offline');
        api.add('Здравствуйте, жду вас у подъезда', at: todayAt(1));
        t.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        await pumpApp(t, services(api), chatScreen(services(api)), lang: lang, brightness: brightness, soft: true);
        t.view.physicalSize = const Size(640, 1136);
        await settle(t);
        // The chips are wider than the screen at this size, so the message is typed.
        await type(t, 'Подъезд 2');
        expect(find.text(ChatStrings(lang)['tapRetry']), findsOneWidget);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      }
    }
  });
}
