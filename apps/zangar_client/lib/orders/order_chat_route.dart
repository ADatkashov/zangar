import 'package:material_ui/material_ui.dart';
import 'package:zangar_chat/zangar_chat.dart';

import '../ui/route_guard.dart';
import 'order_chat.dart';
import 'order_history_screen.dart';

/// A tapped push of a new message: the order's chat, with the order behind it so Back leads there.
void openOrderChatFromPush(NavigatorState nav, ChatServices chat, String orderId) {
  Route<dynamic>? top;
  nav.popUntil((r) {
    top = r;
    return true;
  });
  if (top?.settings.name == ChatServices.routeName(orderId)) {
    chat.poke();
    return;
  }
  pushOnce(nav, 'push:order:$orderId', (_) => OrderHistoryScreen(orderId: orderId));
  nav.push(ChatScreen.route(services: chat, bookingId: orderId, loadHeader: orderChatHeaderLoader(orderId)));
}
