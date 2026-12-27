// Opt-in captures of the order chat (see support/shot.dart); skipped in the normal run.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_chat/zangar_chat.dart';
import 'package:zangar_client/booking/models.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../packages/zangar_chat/test/support/fake_chat_api.dart';
import 'booking_test.dart' show FakeBackend, electrician, pause, signedIn;
import 'orders_fakes.dart';
import 'support/shot.dart';

FakeChatApi _conversation(ChatSide side) {
  final now = CityTime.now();
  DateTime at(int days, int hour, int minute) => DateTime(now.year, now.month, now.day - days, hour, minute);
  const me = ChatAuthor.consumer;
  const master = ChatAuthor.specialist;
  return FakeChatApi(side: side)
    ..add('Здравствуйте! Заказ принял, буду завтра к 14:00.', author: master, at: at(1, 18, 2))
    ..add('Здравствуйте, отлично. Жду вас', author: me, at: at(1, 18, 5))
    ..add('Уже выезжаю', author: master, at: at(0, 13, 31))
    ..add('Подъезд 2', author: me, at: at(0, 13, 33))
    ..add('Позвоните в домофон, квартира на третьем этаже', author: me, at: at(0, 13, 34))
    ..add('Хорошо, буду через 15 минут', author: master, at: at(0, 13, 40))
    ..deliveredUpTo = 5
    ..readUpTo = 4;
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('order chat captures ${brightness.name}', (t) async {
      await loadShotFonts();
      final dark = brightness == Brightness.dark ? '_dark' : '';
      t.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
      phoneChrome(t);
      final api = _conversation(ChatSide.client);
      final shot = GlobalKey();
      final order = FakeOrder('a1', number: 'ZG-1024', status: BookingStatus.enRoute, master: 'Ерлан Сагынов');
      await signedIn(
        t,
        FakeBackend(services: [electrician]),
        openServices: false,
        orders: FakeOrdersApi([order]),
        chat: ChatServices(
          api: api,
          cache: ChatCache(store: ChatStore.memory(), account: () => 'user-1'),
        ),
        wrap: (app) => RepaintBoundary(key: shot, child: app),
      );
      await t.tap(find.byKey(const Key('tab-requests')));
      await pause(t);
      await t.tap(find.byKey(const Key('order-card-a1')));
      await pause(t);
      await shotOf(t, shot, 'client_order_entry$dark');
      await t.tap(find.byKey(const Key('chat-entry')));
      await pause(t);
      await shotOf(t, shot, 'client_chat_active$dark');
      await t.tap(find.byKey(const Key('chat-back')));
      await pause(t);
      order.status = BookingStatus.completed;
      api
        ..canPost = false
        ..closedReason = ChatClosedReason.completed
        ..readUpTo = 5;
      await t.tap(find.byKey(const Key('chat-entry')));
      await pause(t);
      await shotOf(t, shot, 'client_chat_closed$dark');
    }, skip: !shotsEnabled);
  }
}
