import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'order_cancellation_card.dart';
import 'order_presentation.dart';
import 'order_history_steps.dart';
import 'order_v31.dart';
import 'strings.dart';

/// The inline chronology of a cancelled/declined order (BZ-V3-058), built from the partner events.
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
    return Column(
      key: const Key('closed-timeline'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OrderHeading(s['orderProgress']),
        ..._body(context, s),
      ],
    );
  }

  List<Widget> _body(BuildContext context, Strings s) {
    final z = ZV31.of(context);
    if (failed) {
      return [
        Text(s['historyFailed'], key: const Key('history-failed'), style: ZV31Text.body.copyWith(color: z.dangerFg)),
        TextButton(key: const Key('history-retry'), onPressed: onRetry, child: Text(s['retry'])),
      ];
    }
    final list = events;
    if (list == null) return const [ZSkeleton(key: Key('history-loading'), height: 120)];
    if (list.isEmpty) return [Text(s['historyEmpty'], key: const Key('history-empty'), style: ZV31Text.body.copyWith(color: z.inkMuted))];
    final closing = closingEvent(list, order.status);
    final terminal = closing == null ? -1 : list.indexOf(closing);
    // The current specialist name belongs to the latest assignment only.
    final assigned = list.lastIndexWhere((e) => e.action == 'assign');
    return [
      for (var i = 0; i < list.length; i++)
        OrderStepRow(
          key: Key('history-timeline-$i'),
          mark: OrderStepMark.done,
          title: i == terminal && order.status == OrderStatus.cancelled ? s['closedPillCancelled'] : historyEventTitle(s, list[i]),
          caption: (i == assigned ? order.specialistName : null) ?? actorLabel(s, list[i].actorRole),
          time: formatDayTime(s, list[i].at),
        ),
    ];
  }
}
