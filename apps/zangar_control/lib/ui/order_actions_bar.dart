import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../admin/access.dart';
import '../admin/access_scope.dart';
import '../order_actions/order_actions_api.dart';
import 'order_action_dialogs.dart';
import 'strings.dart';

const _cancellable = {
  'pending',
  'confirmed',
  'assigned',
  'accepted',
  'en_route',
  'arrived',
};
const _reschedulable = {'pending', 'confirmed', 'assigned', 'accepted'};

/// Operator actions of the order card (ADR-018): reschedule (045) and cancel (046). Shown only when the order's status
/// allows the action and the operator holds DISPUTES_RESOLVE; the server re-checks both. [onDone] runs after success.
class OrderActionsBar extends StatelessWidget {
  const OrderActionsBar({
    super.key,
    required this.orderId,
    required this.status,
    required this.slot,
    required this.api,
    required this.onDone,
  });
  final String orderId;
  final String status;
  final DateTime slot;
  final OrderActionsApi api;
  final VoidCallback onDone;

  Future<void> _run(BuildContext context, {required bool cancel}) async {
    final s = Strings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => OrderActionDialog(
        orderId: orderId,
        api: api,
        cancel: cancel,
        current: slot,
      ),
    );
    if (ok == true && context.mounted) {
      ZHaptics.success();
      messenger.showSnackBar(
        SnackBar(
          content: Text(cancel ? s['oaDoneCancel'] : s['oaDoneResched']),
        ),
      );
      onDone();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!AccessScope.can(context, Perm.disputesResolve)) {
      return const SizedBox.shrink();
    }
    final canCancel = _cancellable.contains(status);
    final canMove = _reschedulable.contains(status);
    if (!canCancel && !canMove) return const SizedBox.shrink();
    final s = Strings.of(context);
    return Padding(
      key: const Key('order-actions'),
      padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.xs),
      child: Wrap(
        spacing: ZSpace.sm,
        runSpacing: ZSpace.xs,
        children: [
          if (canMove)
            OutlinedButton.icon(
              key: const Key('order-reschedule'),
              onPressed: () => _run(context, cancel: false),
              icon: const Icon(Icons.event_repeat_outlined),
              label: Text(s['oaReschedule']),
            ),
          if (canCancel)
            OutlinedButton.icon(
              key: const Key('order-cancel'),
              onPressed: () => _run(context, cancel: true),
              icon: const Icon(Icons.cancel_outlined),
              label: Text(s['oaCancel']),
            ),
        ],
      ),
    );
  }
}
