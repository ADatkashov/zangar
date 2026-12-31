import 'package:material_ui/material_ui.dart';

import '../access/partner_access.dart';
import '../orders/models.dart';
import 'biz_chrome.dart';
import 'strings.dart';

class OrderHeader extends StatelessWidget {
  const OrderHeader({super.key, required this.order, required this.busy, required this.onReschedule});
  final Order order;
  final bool busy;
  final VoidCallback onReschedule;

  /// Design V2 header: back, order title, reschedule menu (the lifecycle is in OrderTimeline).
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    // Refs 24/30: in-execution and cancelled orders carry their own header
    // title with the order number as a subtitle.
    final inExecution = switch (order.status) {
      OrderStatus.accepted || OrderStatus.enRoute || OrderStatus.arrived || OrderStatus.inProgress => true,
      _ => false,
    };
    final specialTitle = order.status == OrderStatus.cancelled
        ? s['cancelledOrderTitle']
        : order.status == OrderStatus.declined
        ? s['declinedOrderTitle']
        : inExecution
        ? s['executionTitle']
        : null;
    final title =
        specialTitle ?? (order.orderNumber.isNotEmpty ? '${s['orderDetails']} №${order.orderNumber}' : s['orderDetails']);
    return BizHeader(
      title: title,
      subtitle: specialTitle != null && order.orderNumber.isNotEmpty ? '${s['orderWord']} №${order.orderNumber}' : null,
      onBack: () => Navigator.of(context).maybePop(),
      trailing: [
        if (order.canReschedule && PartnerAccessScope.of(context).canDecideOrders)
          PopupMenuButton<String>(
            key: const Key('order-menu'),
            tooltip: s['reschedule'],
            icon: const Icon(Icons.more_horiz),
            enabled: !busy,
            onSelected: (_) => onReschedule(),
            itemBuilder: (context) => [PopupMenuItem(value: 'reschedule', child: Text(s['reschedule']))],
          ),
      ],
    );
  }
}
