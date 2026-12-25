import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'biz_colors.dart';
import 'order_cancellation_card.dart';
import 'order_presentation.dart';
import 'order_surface.dart';
import 'strings.dart';

/// Ref 30 inline chronology of a cancelled/declined order, built from the partner events.
/// The closing event is the red highlighted row.
class ClosedOrderTimeline extends StatelessWidget {
  const ClosedOrderTimeline({super.key, required this.order, required this.events, required this.failed, required this.onRetry});
  final Order order;

  /// Null while loading.
  final List<OrderEvent>? events;
  final bool failed;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    return OrderSurface(
      key: const Key('closed-timeline'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s['historyChronology'], style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: ZSpace.sm),
          ..._body(context, s),
        ],
      ),
    );
  }

  List<Widget> _body(BuildContext context, Strings s) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    if (failed) {
      return [
        Text(s['historyFailed'], key: const Key('history-failed'), style: t.bodyMedium?.copyWith(color: z.danger)),
        TextButton(key: const Key('history-retry'), onPressed: onRetry, child: Text(s['retry'])),
      ];
    }
    final list = events;
    if (list == null) return const [ZSkeleton(key: Key('history-loading'), height: 120)];
    if (list.isEmpty) {
      return [Text(s['historyEmpty'], key: const Key('history-empty'), style: t.bodyMedium?.copyWith(color: z.muted))];
    }
    final closing = closingEvent(list, order.status);
    final terminal = closing == null ? -1 : list.indexOf(closing);
    // The current specialist name belongs to the latest assignment only.
    final assigned = list.lastIndexWhere((e) => e.action == 'assign');
    return [
      for (var i = 0; i < list.length; i++)
        _TimelineRow(
          key: Key('history-timeline-$i'),
          title: i == terminal && order.status == OrderStatus.cancelled ? s['closedPillCancelled'] : historyEventTitle(s, list[i]),
          subtitle: (i == assigned ? order.specialistName : null) ?? actorLabel(s, list[i].actorRole),
          time: formatDayTime(s, list[i].at),
          terminal: i == terminal,
          first: i == 0,
          last: i == list.length - 1,
          beforeTerminal: i + 1 == terminal,
          // No rule around the highlighted row: its tint separates it.
          ruled: i != terminal && i != terminal + 1,
        ),
    ];
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.time,
    required this.terminal,
    required this.first,
    required this.last,
    required this.beforeTerminal,
    required this.ruled,
  });
  final String title;
  final String subtitle;
  final String time;
  final bool terminal;
  final bool first;
  final bool last;
  final bool beforeTerminal;

  /// A rule above the text only, so the connector stays unbroken.
  final bool ruled;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    const violet = BizColors.brand;
    Widget line(bool hidden, bool red) =>
        Expanded(child: Container(width: 2, color: hidden ? Colors.transparent : (red ? z.danger : violet)));
    return Container(
      decoration: BoxDecoration(
        color: terminal ? (dark ? const Color(0xFF3A1F2B) : BizColors.dangerSurface) : null,
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Column(
              children: [
                line(first, terminal),
                Container(
                  width: terminal ? 28 : 24,
                  height: terminal ? 28 : 24,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: terminal ? z.danger : violet),
                  child: Icon(terminal ? Icons.close : Icons.check, size: 16, color: Colors.white),
                ),
                line(last, beforeTerminal),
              ],
            ),
            const SizedBox(width: ZSpace.md),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  border: ruled ? Border(top: BorderSide(color: z.outline.withValues(alpha: 0.6))) : null,
                ),
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                          Text(subtitle, style: t.bodySmall?.copyWith(color: z.muted)),
                        ],
                      ),
                    ),
                    const SizedBox(width: ZSpace.sm),
                    Text(time, style: t.bodyMedium?.copyWith(color: dark ? z.muted : const Color(0xFF3B1E8F))),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
