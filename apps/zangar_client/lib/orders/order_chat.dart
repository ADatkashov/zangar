import 'package:material_ui/material_ui.dart';
import 'package:zangar_chat/zangar_chat.dart';

import '../ui/strings.dart';
import 'orders_models.dart';
import 'orders_widgets.dart' show statusText;
import 'scope.dart';

/// The chat header of an order: only what the order detail returned.
ChatHeader orderChatHeader(Strings s, OrderDetailData d) => ChatHeader(
  name: d.master?.name ?? d.card.masterName ?? '',
  orderNumber: d.card.orderNumber,
  status: statusText(s, d.card.status),
);

Future<ChatHeader?> Function(BuildContext) orderChatHeaderLoader(String orderId) => (context) async {
  final s = Strings.of(context);
  final detail = await OrdersScope.of(context).api.orderDetail(orderId, lang: s.lang);
  return orderChatHeader(s, detail);
};

Route<void> orderChatRoute(ChatServices chat, OrderDetailData d) => ChatScreen.route(
  services: chat,
  bookingId: d.card.id,
  loadHeader: orderChatHeaderLoader(d.card.id),
);

/// The entry of the order screen; kept after completion or cancellation while there is something to read. It is the
/// screen's one row of the master: without a chat to offer, [fallback] (the plain row) is drawn instead.
class OrderChatEntry extends StatelessWidget {
  const OrderChatEntry({super.key, required this.detail, this.fallback});
  final OrderDetailData detail;
  final Widget? fallback;

  @override
  Widget build(BuildContext context) {
    return ChatEntry(
      bookingId: detail.card.id,
      header: orderChatHeader(Strings.of(context), detail),
      loadHeader: orderChatHeaderLoader(detail.card.id),
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      subtitle: detail.master?.specialty,
      fallback: fallback,
    );
  }
}
