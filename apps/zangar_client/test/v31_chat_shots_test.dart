// Opt-in V3.1 captures of the chat and thread screens, the profile and the order cards (see support/shot.dart);
// skipped in the normal run. Frames: 127:104182, 127:104205, 127:104020, 127:104559, 127:104268, 127:104109.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_chat/zangar_chat.dart';
import 'package:zangar_client/booking/models.dart';
import 'package:zangar_client/disputes/thread_screens.dart';
import 'package:zangar_client/disputes/threads_api.dart';
import 'package:zangar_client/shell/support_center.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../packages/zangar_chat/test/support/fake_chat_api.dart';
import 'booking_test.dart' show FakeBackend, electrician, pause, signedIn;
import 'orders_fakes.dart';
import 'orders_test.dart' show tapKey;
import 'support/shot.dart';
import 'threads_test.dart' show FakeThreadsApi;

FakeChatApi _conversation() {
  final now = CityTime.now();
  DateTime at(int hour, int minute) => DateTime(now.year, now.month, now.day, hour, minute);
  return FakeChatApi(side: ChatSide.client)
    ..add('Здравствуйте! Выехал, буду к 14:00.', author: ChatAuthor.specialist, at: at(13, 35))
    ..add('Хорошо. Домофон 18.', author: ChatAuthor.consumer, at: at(13, 37))
    ..add('Принял, спасибо.', author: ChatAuthor.specialist, at: at(13, 38))
    ..deliveredUpTo = 2
    ..readUpTo = 2;
}

List<FakeOrder> _orders() {
  final now = CityTime.now();
  DateTime slot(int days, int hour) => DateTime(now.year, now.month, now.day + days, hour);
  return [
    FakeOrder('a1', number: 'Z-100042', status: BookingStatus.enRoute, title: 'Замена смесителя', master: 'Ерлан Садыков', street: 'ул. Абая, 24', slot: slot(0, 14)),
    FakeOrder('a2', number: 'Z-100043', status: BookingStatus.pending, title: 'Генеральная уборка', street: 'ул. Абая, 24', slot: slot(1, 11)),
    FakeOrder('a3', number: 'Z-100044', status: BookingStatus.confirmed, title: 'Замена розетки', street: 'ул. Абая, 24', slot: slot(3, 10)),
    completedOrder('f2')..disputeOpen = true,
  ];
}

void main() {
  testWidgets('chat, orders and profile captures', skip: !shotsEnabled, (t) async {
    await loadShotFonts();
    phoneChrome(t);
    final key = GlobalKey();
    final api = _conversation();
    final threads = FakeThreadsApi()
      ..seed(const DisputeThreadRef('f2', 'd1'), [
        ThreadMessage(id: 'm1', authorRole: 'control', body: 'Приняли обращение, связываемся с мастером.', photos: const [], createdAt: DateTime(2026, 12, 12, 16, 20)),
        ThreadMessage(id: 'm2', authorRole: 'pro', body: 'Приеду завтра и проверю соединения.', photos: const [], createdAt: DateTime(2026, 12, 12, 16, 41)),
      ])
      ..seed(const SupportThreadRef('418'), [
        ThreadMessage(id: 's1', authorRole: 'control', body: 'Здравствуйте! Напишите номер заказа.', photos: const [], createdAt: DateTime(2026, 12, 12, 10, 20)),
      ]);
    final backend = FakeBackend(services: [electrician])
      ..disputeList.add(const Dispute(id: 'd1', reason: DisputeReason.quality, description: 'Из-под смесителя всё ещё капает.', status: DisputeStatus.open));
    await signedIn(
      t,
      backend,
      openServices: false,
      size: const Size(390, 844), // the canvas of the chat frames
      threads: threads,
      orders: FakeOrdersApi(_orders()),
      chat: ChatServices(api: api, cache: ChatCache(store: ChatStore.memory(), account: () => 'user-1')),
      wrap: (app) => RepaintBoundary(key: key, child: app),
    );
    await t.tap(find.byKey(const Key('tab-profile')));
    await pause(t);
    await shotOf(t, key, 'profile');
    await t.tap(find.byKey(const Key('tab-requests')));
    await pause(t);
    await shotOf(t, key, 'orders');
    await tapKey(t, 'order-card-a1');
    await shotOf(t, key, 'order-active');
    await tapKey(t, 'chat-entry');
    await shotOf(t, key, 'chat');
    api.sendError = const ChatException(0, 'offline');
    await t.enterText(find.byKey(const Key('chat-input')), 'Спасибо, буду дома.');
    await t.pump();
    await t.tap(find.byKey(const Key('chat-send')));
    await pause(t);
    await shotOf(t, key, 'chat-failed');
    api
      ..sendError = null
      ..canPost = false
      ..closedReason = ChatClosedReason.completed;
    await t.tap(find.byKey(const Key('chat-back')));
    await pause(t);
    await tapKey(t, 'chat-entry');
    await shotOf(t, key, 'chat-closed');
    await t.tap(find.byKey(const Key('chat-back')));
    await pause(t);
    await t.tap(find.byKey(const Key('checkout-back')));
    await pause(t);
    await tapKey(t, 'orders-tab-completed');
    await tapKey(t, 'order-card-f2');
    await shotOf(t, key, 'order-finished');
    await tapKey(t, 'history-dispute-open');
    await shotOf(t, key, 'dispute-thread');
    await tapKey(t, 'thread-add-message');
    await shotOf(t, key, 'dispute-composer');

    final nav = t.state<NavigatorState>(find.byType(Navigator).first);
    nav.popUntil((r) => r.isFirst);
    await pause(t);
    nav.push(MaterialPageRoute<void>(builder: (_) => SupportThreadScreen(request: SupportRequest(
      id: '418', category: SupportCategory.order, message: 'Не могу прикрепить чек к заказу №Z-100042.', answered: false, createdAt: DateTime(2026, 12, 12, 10, 2)))));
    await pause(t);
    await shotOf(t, key, 'support-thread');
  });
}
