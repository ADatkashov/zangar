import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_chat/zangar_chat.dart';
import 'package:zangar_design/zangar_design.dart';

import 'support/fake_chat.dart';

DateTime daysAgo(int days, int minute) {
  final now = CityTime.now();
  return DateTime(now.year, now.month, now.day - days, 9, minute);
}

Future<void> type(WidgetTester t, String text) async {
  await t.enterText(find.byKey(const Key('chat-input')), text);
  await t.pump();
  await t.tap(find.byKey(const Key('chat-send')));
  await settle(t);
}

void main() {
  testWidgets('header, date separators, sides, times and statuses', (t) async {
    final api = FakeChatApi();
    api
      ..add('Здравствуйте', at: daysAgo(1, 5))
      ..add('Жду вас', author: ChatAuthor.consumer, at: daysAgo(0, 7))
      ..deliveredUpTo = 2;
    await pumpApp(t, services(api), chatScreen(services(api)));
    expect(find.text('Ерлан Сагынов'), findsOneWidget);
    expect(find.text('Заказ № Z-1024 · Мастер в пути'), findsOneWidget);
    expect(find.text('Вчера'), findsOneWidget);
    expect(find.text('Сегодня'), findsOneWidget);
    expect(find.text('09:05'), findsOneWidget);
    expect(find.text('Доставлено'), findsOneWidget);
    expect(t.getTopLeft(find.text('Здравствуйте')).dx, lessThan(100));
    final own = find.byKey(const ValueKey('consumer|c-2'));
    final ownText = find.descendant(of: own, matching: find.text('Жду вас'));
    expect(t.getTopRight(find.descendant(of: own, matching: find.byType(DecoratedBox)).first).dx, 384);
    expect(t.getTopLeft(find.text('Здравствуйте')).dy, lessThan(t.getTopLeft(ownText).dy));
  });

  testWidgets('typing sends, the field clears, quick replies send; the other side is marked read', (t) async {
    final api = FakeChatApi();
    api.add('Уже выезжаю');
    await pumpApp(t, services(api), chatScreen(services(api)));
    expect(api.myReadSeq, 1);
    expect(t.widget<IconButton>(find.byKey(const Key('chat-send'))).onPressed, isNull);
    await type(t, 'Хорошо');
    expect(api.stored.last.body, 'Хорошо');
    expect(t.widget<TextField>(find.byKey(const Key('chat-input'))).controller!.text, isEmpty);
    expect(find.text('Отправлено'), findsOneWidget);
    expect(find.text('Позвоните в домофон'), findsOneWidget);
    await t.tap(find.byKey(const Key('chat-quick-0')));
    await settle(t);
    expect(api.stored.last.body, 'Жду вас');
    expect(t.widget<TextField>(find.byKey(const Key('chat-input'))).maxLength, 1000);
  });

  testWidgets('a failed message is retried from its status line', (t) async {
    final api = FakeChatApi()..sendError = const ChatException(0, 'offline');
    await pumpApp(t, services(api), chatScreen(services(api)));
    await type(t, 'Подъезд 2');
    expect(find.text('Не отправлено'), findsOneWidget);
    expect(find.byKey(const Key('chat-offline')), findsOneWidget);
    api.sendError = null;
    await t.tap(find.byKey(const Key('chat-retry')));
    await settle(t);
    expect(find.text('Отправлено'), findsOneWidget);
    expect(find.byKey(const Key('chat-offline')), findsNothing);
    expect(api.attempts.toSet(), hasLength(1));
  });

  testWidgets('429 says so in plain words', (t) async {
    final api = FakeChatApi()..sendError = const ChatException(429, 'chat_rate_limited');
    await pumpApp(t, services(api), chatScreen(services(api)));
    await type(t, 'раз');
    expect(find.text('Слишком много сообщений. Подождите минуту и повторите.'), findsOneWidget);
  });

  testWidgets('every closed reason replaces the composer with its text and keeps the history', (t) async {
    for (final (reason, text) in [
      (ChatClosedReason.completed, 'Заказ завершён. Переписка доступна только для чтения'),
      (ChatClosedReason.cancelled, 'Заказ отменён. Переписка доступна только для чтения'),
      (ChatClosedReason.declined, 'Заказ отклонён. Переписка доступна только для чтения'),
      (ChatClosedReason.noSpecialist, 'Мастер не назначен. Переписка доступна только для чтения'),
    ]) {
      final api = FakeChatApi()
        ..canPost = false
        ..closedReason = reason;
      api.add('История');
      await pumpApp(t, services(api), chatScreen(services(api)));
      expect(find.text(text), findsOneWidget);
      expect(find.text('История'), findsOneWidget);
      expect(find.byKey(const Key('chat-input')), findsNothing);
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('realtime: new messages arrive, closing and revocation take effect', (t) async {
    final api = FakeChatApi();
    api.add('первое');
    final (client, sockets) = fakeRealtime();
    await pumpApp(t, services(api), chatScreen(services(api)), realtime: client);
    api.add('пришло позже');
    sockets.last.signal('message_created', booking: 'other');
    await settle(t);
    expect(find.text('пришло позже'), findsNothing);
    sockets.last.signal('message_created');
    await settle(t);
    expect(find.text('пришло позже'), findsOneWidget);
    api
      ..canPost = false
      ..closedReason = ChatClosedReason.completed;
    sockets.last.signal('chat_closed');
    await settle(t);
    expect(find.byKey(const Key('chat-closed')), findsOneWidget);
    api.pageError = const ChatException(404, 'order_not_found');
    sockets.last.signal('chat_access_revoked');
    await settle(t);
    expect(find.byKey(const Key('chat-revoked')), findsOneWidget);
    expect(find.text('первое'), findsNothing);
  });

  testWidgets('nothing is marked read in the background; resume catches up and reads', (t) async {
    final api = FakeChatApi();
    final chat = services(api);
    await pumpApp(t, chat, chatScreen(chat));
    expect(chat.presence.isShowing('b1'), isTrue);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await settle(t);
    expect(chat.presence.isShowing('b1'), isFalse);
    api.add('пока свернуто');
    chat.poke();
    await settle(t);
    expect(api.myReadSeq, 0);
    expect(api.myDelivered, 1);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(t);
    expect(api.myReadSeq, 1);
    expect(chat.presence.isShowing('b1'), isTrue);
  });

  testWidgets('a covered chat is not visible', (t) async {
    final api = FakeChatApi();
    final chat = services(api);
    await pumpApp(t, chat, chatScreen(chat));
    final nav = t.state<NavigatorState>(find.byType(Navigator));
    nav.push(MaterialPageRoute<void>(builder: (_) => const Scaffold()));
    await settle(t);
    expect(chat.presence.isShowing('b1'), isFalse);
    nav.pop();
    await settle(t);
    expect(chat.presence.isShowing('b1'), isTrue);
  });

  testWidgets('scrolling up loads older pages; new messages follow only someone at the bottom', (t) async {
    final api = FakeChatApi(pageSize: 20);
    for (var i = 1; i <= 45; i++) {
      api.add('сообщение $i', at: daysAgo(0, i));
    }
    final (client, sockets) = fakeRealtime();
    await pumpApp(t, services(api), chatScreen(services(api)), realtime: client);
    expect(find.text('сообщение 45'), findsOneWidget);
    final list = find.byKey(const Key('chat-messages'));

    api.add('внизу', at: daysAgo(0, 50));
    sockets.last.signal('message_created');
    await settle(t);
    expect(find.text('внизу'), findsOneWidget);

    await t.drag(list, const Offset(0, 500));
    await settle(t);
    final anchor = find.text('сообщение 35');
    final before = t.getTopLeft(anchor);
    api.add('пока читаю', at: daysAgo(0, 51));
    sockets.last.signal('message_created');
    await settle(t);
    expect(t.getTopLeft(anchor), before, reason: 'reading is not interrupted');
    expect(find.text('пока читаю').hitTestable(), findsNothing);
    expect(find.byKey(const Key('chat-to-bottom')), findsOneWidget);
    expect(find.descendant(of: find.byType(Badge), matching: find.text('1')), findsOneWidget);

    await t.tap(find.byKey(const Key('chat-to-bottom')));
    await settle(t);
    expect(find.text('пока читаю').hitTestable(), findsOneWidget);

    for (var i = 0; i < 12; i++) {
      await t.drag(list, const Offset(0, 600));
      await settle(t);
    }
    expect(api.pages.where((p) => p.before != null), hasLength(2));
    expect(find.text('сообщение 1'), findsOneWidget);
  });

  testWidgets('empty, failed and offline first load', (t) async {
    final api = FakeChatApi()..pageError = const ChatException(0, 'offline');
    await pumpApp(t, services(api), chatScreen(services(api)));
    expect(find.byKey(const Key('chat-failed')), findsOneWidget);
    api.pageError = null;
    await t.tap(find.text('Повторить'));
    await settle(t);
    expect(find.byKey(const Key('chat-empty')), findsOneWidget);
  });

  testWidgets('RU, KK and EN, light and dark, on a narrow phone with large text', (t) async {
    for (final lang in ['ru', 'kk', 'en']) {
      for (final brightness in Brightness.values) {
        final api = FakeChatApi(side: ChatSide.specialist)..sendError = const ChatException(0, 'offline');
        api.add('Здравствуйте, жду вас у подъезда', at: daysAgo(0, 1));
        t.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        await pumpApp(t, services(api), chatScreen(services(api)), lang: lang, brightness: brightness);
        t.view.physicalSize = const Size(640, 1136);
        await settle(t);
        final s = ChatStrings(lang);
        expect(find.text(s['today']), findsOneWidget);
        expect(find.text(s['hint']), findsOneWidget);
        expect(find.text(s['quick_specialist_1']), findsOneWidget);
        await t.tap(find.byKey(const Key('chat-quick-0')));
        await settle(t);
        expect(find.text(s['status_failed']), findsOneWidget);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      }
    }
  });

  group('order screen entry', () {
    Widget order(FakeChatApi api) => const Scaffold(
      body: ChatEntry(bookingId: 'b1', header: ChatHeader(name: 'Ерлан Сагынов', orderNumber: 'Z-1024')),
    );

    testWidgets('badge updates live, opening reads and clears it', (t) async {
      final api = FakeChatApi();
      api.add('Уже выезжаю');
      final (client, sockets) = fakeRealtime();
      await pumpApp(t, services(api), order(api), realtime: client);
      expect(find.text('Написать мастеру'), findsOneWidget);
      expect(find.text('ЕС'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Непрочитанных сообщений: 1')), findsOneWidget);
      expect(api.receiptCalls, [(delivered: 1, read: null)]);
      api.add('Скоро буду');
      sockets.last.signal('message_created');
      await settle(t);
      expect(find.text('2'), findsOneWidget);
      await t.tap(find.byKey(const Key('chat-entry')));
      await settle(t);
      expect(api.myReadSeq, 2);
      await t.tap(find.byKey(const Key('chat-back')));
      await settle(t);
      expect(find.text('2'), findsNothing);
    });

    testWidgets('after closing it stays only with history; revoked or never assigned it is hidden', (t) async {
      final api = FakeChatApi()
        ..canPost = false
        ..closedReason = ChatClosedReason.completed;
      await pumpApp(t, services(api), order(api));
      expect(find.byKey(const Key('chat-entry')), findsNothing);
      await t.pumpWidget(const SizedBox());
      api.add('было');
      await pumpApp(t, services(api), order(api));
      expect(find.text('История переписки'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      api.pageError = const ChatException(404, 'order_not_found');
      await pumpApp(t, services(api), order(api));
      expect(find.byKey(const Key('chat-entry')), findsNothing);
    });

    testWidgets('offline the entry comes from the cached thread', (t) async {
      final values = <String, String>{};
      final api = FakeChatApi();
      api.add('Уже выезжаю');
      final chat = services(api, values: values);
      await pumpApp(t, chat, chatScreen(chat));
      await t.pumpWidget(const SizedBox());
      api.pageError = const ChatException(0, 'offline');
      await pumpApp(t, services(api, values: values), order(api));
      expect(find.byKey(const Key('chat-entry')), findsOneWidget);
    });
  });
}
