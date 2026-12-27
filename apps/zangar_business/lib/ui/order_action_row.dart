import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../access/partner_access.dart';
import '../orders/models.dart';
import 'strings.dart';

/// Ref 18 bottom bar: outlined secondary («Перенести») and filled primary
/// (assign / replace master) side by side. Null callbacks hide the button.
class OrderActionRow extends StatelessWidget {
  const OrderActionRow({super.key, required this.order, required this.busy, required this.onReschedule, required this.onAssign});
  final Order order;
  final bool busy;
  final VoidCallback onReschedule;
  final VoidCallback onAssign;

  /// Whether the order allows at least one of the two actions.
  static bool shownFor(Order order) => order.canReschedule || order.canAssign;

  /// Whether the bottom bar may have an action (decide, cancel, reschedule, assign; an order in progress may be completed by the company).
  /// Deciding, cancelling, rescheduling and assigning need BOOKINGS_WRITE (OWNER, MANAGER); completing needs BOOKINGS_COMPLETE.
  static bool barShownFor(Order order, [PartnerPermissions access = PartnerPermissions.open]) =>
      (access.canDecideOrders && (order.canDecide || order.canCancel || shownFor(order))) ||
      (access.canComplete && order.status == OrderStatus.inProgress);

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    Widget label(String text) => Text(text, maxLines: 1, overflow: TextOverflow.ellipsis);
    return Row(
      children: [
        if (order.canReschedule)
          Expanded(
            child: OutlinedButton(key: const Key('action-reschedule'), onPressed: busy ? null : onReschedule, child: label(s['reschedule'])),
          ),
        if (order.canReschedule && order.canAssign) const SizedBox(width: ZSpace.sm),
        if (order.canAssign)
          Expanded(
            child: FilledButton(
              key: const Key('action-assign'),
              onPressed: busy ? null : onAssign,
              child: label(order.specialistId != null ? s['replace'] : s['assign']),
            ),
          ),
      ],
    );
  }
}
