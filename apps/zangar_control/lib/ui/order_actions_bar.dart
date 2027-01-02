import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../admin/access.dart';
import '../admin/access_scope.dart';
import '../order_actions/order_actions_api.dart';
import 'localization/wire_strings.dart';
import 'order_action_dialogs.dart';
import 'order_v31.dart';
import 'strings.dart';

const _cancellable = {'pending', 'confirmed', 'assigned', 'accepted', 'en_route', 'arrived'};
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
    this.stacked = false,
    this.split = false,
  });
  final String orderId;
  final String status;
  final DateTime slot;
  final OrderActionsApi api;
  final VoidCallback onDone;

  /// Full-width buttons one under another (the side panel) instead of a row (the order card).
  final bool stacked;

  /// Two equal buttons with short words (the phone card).
  final bool split;

  Future<void> _run(BuildContext context, {required bool cancel}) async {
    final s = Strings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => OrderActionDialog(orderId: orderId, api: api, cancel: cancel, current: slot),
    );
    if (ok == true && context.mounted) {
      ZHaptics.success();
      messenger.showSnackBar(SnackBar(content: Text(cancel ? s['oaDoneCancel'] : s['oaDoneResched'])));
      onDone();
    }
  }

  @override
  Widget build(BuildContext context) => OrderV31Theme(builder: _bar);

  Widget _bar(BuildContext context) {
    if (!AccessScope.can(context, Perm.disputesResolve)) {
      return const SizedBox.shrink();
    }
    final canCancel = _cancellable.contains(status);
    final canMove = _reschedulable.contains(status);
    if (!canCancel && !canMove) return const SizedBox.shrink();
    final s = Strings.of(context);
    final reschedule = FilledButton.icon(
      key: const Key('order-reschedule'),
      onPressed: () => _run(context, cancel: false),
      icon: const ZV31Icon(ZV31Glyph.calendar, size: 20),
      label: Text(split ? WireStrings.of(context)['oaMoveShort'] : s['oaReschedule'], textAlign: TextAlign.center),
    );
    final z = ZV31.of(context);
    final cancel = FilledButton(
      key: const Key('order-cancel'),
      onPressed: () => _run(context, cancel: true),
      style: FilledButton.styleFrom(backgroundColor: z.dangerBg, foregroundColor: z.dangerFg),
      child: Text(split ? WireStrings.of(context)['oaCancelShort'] : s['oaCancel'], textAlign: TextAlign.center),
    );
    if (split) {
      return Row(
        key: const Key('order-actions'),
        spacing: 8,
        children: [if (canCancel) Expanded(child: cancel), if (canMove) Expanded(child: reschedule)],
      );
    }
    if (stacked) {
      return Column(
        key: const Key('order-actions'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [if (canMove) reschedule, if (canCancel) cancel],
      );
    }
    return Wrap(
      key: const Key('order-actions'),
      spacing: 12,
      runSpacing: 8,
      children: [if (canCancel) cancel, if (canMove) reschedule],
    );
  }
}
