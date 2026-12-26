import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'biz_chrome.dart';
import 'biz_colors.dart';
import 'strings.dart';

class OrderHeader extends StatelessWidget {
  const OrderHeader({super.key, required this.order, required this.busy, required this.stepTimes, required this.onReschedule});
  final Order order;
  final bool busy;
  final Map<int, String> stepTimes;
  final VoidCallback onReschedule;

  /// Violet reference header (ref 18): wordmark row, order title, lifecycle stepper.
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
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
    return ZIosStatusBarOnDark(child: Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [BizColors.violetDeep, BizColors.brand, BizColors.violetSoft],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          // Ref 30: without a stepper the summary card follows the subtitle closely.
          padding: EdgeInsets.fromLTRB(ZSpace.sm, ZSpace.xs, ZSpace.sm, closed ? ZSpace.xs : ZSpace.md),
          child: Column(
            children: [
              Row(
                children: [
                  BackButton(color: Colors.white, onPressed: () => Navigator.of(context).maybePop()),
                  const SizedBox(width: ZSpace.xs),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: MediaQuery.withNoTextScaling(child: const BizBrand()),
                      ),
                    ),
                  ),
                  if (order.canReschedule)
                    PopupMenuButton<String>(
                      key: const Key('order-menu'),
                      tooltip: s['reschedule'],
                      icon: const Icon(Icons.more_horiz, color: Colors.white),
                      enabled: !busy,
                      onSelected: (_) => onReschedule(),
                      itemBuilder: (context) => [PopupMenuItem(value: 'reschedule', child: Text(s['reschedule']))],
                    ),
                ],
              ),
              const SizedBox(height: ZSpace.sm),
              Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
              ),
              if (specialTitle != null && order.orderNumber.isNotEmpty) ...[
                const SizedBox(height: ZSpace.xs),
                Text(
                  '${s['orderWord']} №${order.orderNumber}',
                  textAlign: TextAlign.center,
                  style: t.bodyMedium?.copyWith(color: Colors.white.withValues(alpha: 0.85)),
                ),
              ],
              // Ref 30: a cancelled/declined order has no lifecycle to show, the header stays title-only.
              // Ref 24: during execution the stepper is a card in the body.
              if (!closed && !inExecution) ...[
                const SizedBox(height: ZSpace.md),
                _stepper(context, s),
              ],
            ],
          ),
        ),
      ),
    ));
  }

  Widget _stepper(BuildContext context, Strings s) {
    final t = Theme.of(context).textTheme;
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
                    color: (done || i <= current) && !(muted && i == current) ? Colors.white : const Color(0xFF6F2CEA),
                    border: Border.all(color: Colors.white.withValues(alpha: muted ? 0.35 : 0.9), width: 2),
                  ),
                  child: Icon(
                    done || i < current || i == 0
                        ? Icons.check
                        : i == current
                        ? Icons.play_arrow
                        : null,
                    size: 16,
                    color: BizColors.brand,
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
                    color: Colors.white.withValues(alpha: muted ? 0.5 : (i <= current || done ? 1 : 0.65)),
                    fontWeight: i == current || done ? FontWeight.w700 : null,
                  ),
                ),
                if (stepTimes[i] != null)
                  Text(stepTimes[i]!, style: t.bodySmall?.copyWith(color: Colors.white.withValues(alpha: 0.75))),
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
            child: Container(height: 2, color: Colors.white.withValues(alpha: muted ? 0.3 : 0.7)),
          ),
          row,
        ],
      ),
    );
  }
}
