import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../access/partner_access.dart';
import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'order_action_row.dart';
import 'order_dispute.dart';
import 'order_work_blocks.dart';
import 'strings.dart';

/// The order screen's bottom actions (confirm / decline, reschedule / assign, complete, cancel), filtered by what
/// the signed-in role may do; empty when nothing applies. The server remains the authority.
class OrderBottomBar extends StatelessWidget {
  const OrderBottomBar({
    super.key,
    required this.order,
    required this.api,
    required this.busy,
    required this.guard,
    required this.onConfirm,
    required this.onDecline,
    required this.onCancel,
    required this.onReschedule,
    required this.onAssign,
    required this.disputes,
    required this.onDisputeChanged,
    this.offerDispute = true,
    this.completeLabel,
  });

  /// False where another view carries «Открыть спор».
  final bool offerDispute;

  /// Replaces «Завершить заказ», e.g. with the amount in force.
  final String? completeLabel;

  final Order order;
  final OrdersApi api;
  final bool busy;
  final Future<void> Function(Future<Order> Function()) guard;
  final VoidCallback onConfirm;
  final VoidCallback onDecline;
  final VoidCallback onCancel;
  final VoidCallback onReschedule;
  final VoidCallback onAssign;
  final List<OrderDispute>? disputes;
  final Future<void> Function() onDisputeChanged;

  @override
  Widget build(BuildContext context) {
    final access = PartnerAccessScope.of(context);
    if (!OrderActionRow.barShownFor(order, access) && !OrderDisputeButton.shownFor(order, api, disputes, access)) {
      return const SizedBox.shrink();
    }
    final s = Strings.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (access.canDecideOrders) ..._decisions(s),
            OrderCompleteButton(api: api, order: order, busy: busy, guard: guard, label: completeLabel),
            if (offerDispute || openDisputeOf(order, disputes) != null)
              OrderDisputeButton(order: order, api: api, disputes: disputes, busy: busy, onChanged: onDisputeChanged),
            if (access.canDecideOrders && order.canCancel && !order.canDecide) ...[
              const SizedBox(height: ZSpace.sm),
              OutlinedButton(key: const Key('action-cancel'), onPressed: busy ? null : onCancel, child: Text(s['cancelOrder'])),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _decisions(Strings s) {
    if (!order.canDecide) {
      return [
        if (OrderActionRow.shownFor(order)) OrderActionRow(order: order, busy: busy, onReschedule: onReschedule, onAssign: onAssign),
      ];
    }
    return [
      FilledButton(key: const Key('action-confirm'), onPressed: busy ? null : onConfirm, child: Text(busy ? '…' : s['confirm'])),
      const SizedBox(height: ZSpace.sm),
      OutlinedButton(key: const Key('action-decline'), onPressed: busy ? null : onDecline, child: Text(s['decline'])),
    ];
  }
}
