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
        _Step(
          key: Key('history-timeline-$i'),
          mark: open && i == events.length - 1 ? _Mark.current : _Mark.done,
          title: historyEventTitle(s, events[i]),
          caption: actorLabel(s, events[i].actorRole),
          time: formatDayTime(s, events[i].at),
        ),
      if (open) _Step(key: const Key('history-pending'), mark: _Mark.pending, title: s['historyFinishStep']),
    ]);
  }
}

enum _Mark { done, current, pending }

class _Step extends StatelessWidget {
  const _Step({super.key, required this.mark, required this.title, this.caption, this.time});
  final _Mark mark;
  final String title;
  final String? caption;
  final String? time;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final style = mark == _Mark.current ? ZV31Text.bodyStrong : ZV31Text.body;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: mark == _Mark.done ? z.primary : (mark == _Mark.current ? z.primarySoft : z.surface),
            border: Border.all(color: mark == _Mark.pending ? z.controlBorder : z.primary, width: 2),
          ),
          child: switch (mark) {
            _Mark.done => Icon(Icons.check, size: 14, color: z.onPrimary),
            _Mark.current => Icon(Icons.circle, size: 8, color: z.primary),
            _Mark.pending => null,
          },
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: style.copyWith(color: mark == _Mark.pending ? z.inkMuted : z.ink)),
            if (caption != null) Text(caption!, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
          ]),
        ),
        if (time != null) ...[const SizedBox(width: 8), Text(time!, style: ZV31Text.caption.copyWith(color: z.inkMuted))],
      ]),
    );
  }
}
