import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'order_presentation.dart' show actorLabel, historyEventTitle;
import 'strings.dart';

/// The chronology as V3.1 steps: done steps are filled, the latest step of an open order is ringed, and the
/// completion that has not happened yet closes the list.
class OrderHistorySteps extends StatelessWidget {
  const OrderHistorySteps({super.key, required this.events, required this.status});
  final List<OrderEvent> events;
  final OrderStatus status;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final open = status != OrderStatus.completed && status != OrderStatus.cancelled && status != OrderStatus.declined;
    return Column(children: [
      for (var i = 0; i < events.length; i++)
        OrderStepRow(
          key: Key('history-timeline-$i'),
          mark: open && i == events.length - 1 ? OrderStepMark.current : OrderStepMark.done,
          title: historyEventTitle(s, events[i]),
          caption: actorLabel(s, events[i].actorRole),
          time: formatDayTime(s, events[i].at),
        ),
      if (open) OrderStepRow(key: const Key('history-pending'), mark: OrderStepMark.pending, title: s['historyFinishStep']),
    ]);
  }
}

enum OrderStepMark { done, current, pending }

class OrderStepRow extends StatelessWidget {
  const OrderStepRow({super.key, required this.mark, required this.title, this.caption, this.time});
  final OrderStepMark mark;
  final String title;
  final String? caption;
  final String? time;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final style = mark == OrderStepMark.current ? ZV31Text.bodyStrong : ZV31Text.body;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: mark == OrderStepMark.done ? z.primary : (mark == OrderStepMark.current ? z.primarySoft : z.surface),
            border: Border.all(color: mark == OrderStepMark.pending ? z.controlBorder : z.primary, width: 2),
          ),
          child: switch (mark) {
            OrderStepMark.done => Icon(Icons.check, size: 14, color: z.onPrimary),
            OrderStepMark.current => Icon(Icons.circle, size: 8, color: z.primary),
            OrderStepMark.pending => null,
          },
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: style.copyWith(color: mark == OrderStepMark.pending ? z.inkMuted : z.ink)),
            if (caption != null) Text(caption!, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
          ]),
        ),
        if (time != null) ...[const SizedBox(width: 8), Text(time!, style: ZV31Text.caption.copyWith(color: z.inkMuted))],
      ]),
    );
  }
}
