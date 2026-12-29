import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'biz_chrome.dart';
import 'strings.dart';

class OrderHeader extends StatelessWidget {
  const OrderHeader({super.key, required this.order, required this.busy, required this.stepTimes, required this.onReschedule});
  final Order order;
  final bool busy;
  final Map<int, String> stepTimes;
  final VoidCallback onReschedule;

  /// Design V2 header: back, order title, reschedule menu and the lifecycle stepper card.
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
    final closed = order.status == OrderStatus.cancelled || order.status == OrderStatus.declined;
    final title =
        specialTitle ?? (order.orderNumber.isNotEmpty ? '${s['orderDetails']} №${order.orderNumber}' : s['orderDetails']);
    return BizHeader(
      title: title,
      subtitle: specialTitle != null && order.orderNumber.isNotEmpty ? '${s['orderWord']} №${order.orderNumber}' : null,
      onBack: () => Navigator.of(context).maybePop(),
      trailing: [
        if (order.canReschedule)
          PopupMenuButton<String>(
            key: const Key('order-menu'),
            tooltip: s['reschedule'],
            icon: const Icon(Icons.more_horiz),
            enabled: !busy,
            onSelected: (_) => onReschedule(),
            itemBuilder: (context) => [PopupMenuItem(value: 'reschedule', child: Text(s['reschedule']))],
          ),
      ],
      // A closed order has no lifecycle to show; during execution the stepper is a card in the body.
      bottom: closed || inExecution ? null : Card(
        margin: EdgeInsets.zero,
        child: Padding(padding: const EdgeInsets.all(ZSpace.sm + ZSpace.xs), child: _stepper(context, s)),
      ),
    );
  }

  Widget _stepper(BuildContext context, Strings s) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final primary = Theme.of(context).colorScheme.primary;
    final labels = [s['stepCreated'], s['stepInWork'], s['stepExecution'], s['stepDone']];
    final current = switch (order.status) {
      OrderStatus.pending || OrderStatus.confirmed || OrderStatus.declined || OrderStatus.cancelled => 0,
      OrderStatus.assigned || OrderStatus.accepted || OrderStatus.enRoute => 1,
      OrderStatus.arrived || OrderStatus.inProgress => 2,
      OrderStatus.completed => 3,
    };
    final muted = order.status == OrderStatus.declined || order.status == OrderStatus.cancelled;
    final done = order.status == OrderStatus.completed;
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < labels.length; i++) ...[
          Expanded(
            child: Column(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: (done || i <= current) && !(muted && i == current) ? primary : z.primaryContainer,
                    border: Border.all(color: i <= current || done ? primary : z.outline, width: 2),
                  ),
                  child: Icon(
                    done || i < current || i == 0
                        ? Icons.check
                        : i == current
                        ? Icons.play_arrow
                        : null,
                    size: 16,
                    color: Theme.of(context).colorScheme.onPrimary,
                  ),
                ),
                const SizedBox(height: ZSpace.xs),
                Text(
                  labels[i],
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: t.bodySmall?.copyWith(
                    color: !muted && (i <= current || done) ? z.ink : z.muted,
                    fontWeight: i == current || done ? FontWeight.w700 : null,
                  ),
                ),
                if (stepTimes[i] != null)
                  Text(stepTimes[i]!, style: t.bodySmall?.copyWith(color: z.muted)),
              ],
            ),
          ),
        ],
      ],
    );
    return LayoutBuilder(
      builder: (context, c) => Stack(
        children: [
          Positioned(
            top: 14,
            left: c.maxWidth / 8,
            right: c.maxWidth / 8,
            child: Container(height: 2, color: z.outline),
          ),
          row,
        ],
      ),
    );
  }
}
