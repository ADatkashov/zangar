import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'calendar_format.dart';
import 'strings.dart';

/// One row of the day: a specialist, or the orders nobody has been assigned to ([id] null).
typedef TimelineRow = ({String? id, String name, List<Order> orders});

/// The hours on the axis: 08 to 20, widened when a booking of the day falls outside them.
({int from, int to}) timelineHours(Iterable<Order> orders) {
  var from = 8, to = 20;
  for (final o in orders) {
    final end = endOf(o) ?? o.slot.add(const Duration(minutes: 1));
    final last = DateUtils.isSameDay(end, o.slot) ? end.hour + (end.minute > 0 ? 1 : 0) : 24;
    if (o.slot.hour < from) from = o.slot.hour;
    if (last > to) to = last;
  }
  return (from: from, to: to);
}

class CalendarTimeline extends StatelessWidget {
  const CalendarTimeline({super.key, required this.rows, required this.selected, required this.onSelect, required this.onOrder});

  final List<TimelineRow> rows;

  /// The specialist the list below is narrowed to.
  final String? selected;
  final ValueChanged<String> onSelect;
  final ValueChanged<Order> onOrder;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final hours = timelineHours([for (final row in rows) ...row.orders]);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: MediaQuery.textScalerOf(context).scale(18),
            child: LayoutBuilder(
              builder: (context, box) => Stack(
                clipBehavior: Clip.none,
                children: [
                  for (var h = hours.from; h <= hours.to; h += 3)
                    Positioned(
                      left: (h - hours.from) / (hours.to - hours.from) * box.maxWidth - (h == hours.to ? 16 : 0),
                      child: Text(h.toString().padLeft(2, '0'), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                    ),
                ],
              ),
            ),
          ),
          for (final row in rows) _row(context, row, hours),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, TimelineRow row, ({int from, int to}) hours) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final id = row.id;
    final chosen = id != null && id == selected;
    final titles = row.orders.map((o) => o.serviceTitle.toLowerCase()).join(', ');
    final note = id == null ? '${row.orders.length} · $titles' : (titles.isEmpty ? s['calFree'] : titles);
    final label = Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: row.name, style: ZV31Text.captionStrong.copyWith(color: chosen ? z.primary : z.ink)),
            const TextSpan(text: '  '),
            TextSpan(text: note, style: ZV31Text.caption.copyWith(color: id == null ? z.warningFg : z.inkMuted)),
          ],
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (id == null)
          label
        else
          Semantics(
            button: true,
            selected: chosen,
            child: InkWell(key: Key('calendar-row-$id'), onTap: () => onSelect(id), child: label),
          ),
        _Track(
          orders: row.orders,
          hours: hours,
          unassigned: id == null,
          color: chosen ? z.primarySoft : z.surfaceAlt,
          onTap: id == null ? null : () => onSelect(id),
          onOrder: onOrder,
        ),
      ],
    );
  }
}

/// The blocks of one row; bookings that overlap go to a further lane.
class _Track extends StatelessWidget {
  const _Track({required this.orders, required this.hours, required this.unassigned, required this.color, this.onTap, required this.onOrder});

  final List<Order> orders;
  final ({int from, int to}) hours;
  final bool unassigned;
  final Color color;
  final VoidCallback? onTap;
  final ValueChanged<Order> onOrder;

  static const _lane = 36.0, _minBlock = 44.0;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final lane = MediaQuery.textScalerOf(context).scale(_lane).clamp(_lane, _lane * 1.6);
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth;
        final span = (hours.to - hours.from) * 60;
        final blocks = <({Order order, double left, double width, int lane})>[];
        final laneEnds = <double>[];
        for (final order in orders) {
          final start = (order.slot.hour - hours.from) * 60 + order.slot.minute;
          final size = ((order.slotMinutes ?? 0) / span * width).clamp(_minBlock, width);
          final left = (start / span * width).clamp(0.0, width - size);
          var index = laneEnds.indexWhere((end) => end <= left);
          if (index < 0) {
            index = laneEnds.length;
            laneEnds.add(0);
          }
          laneEnds[index] = left + size + 2;
          blocks.add((order: order, left: left, width: size, lane: index));
        }
        return GestureDetector(
          onTap: onTap,
          child: Container(
            height: lane * (laneEnds.isEmpty ? 1 : laneEnds.length),
            margin: const EdgeInsets.only(bottom: 4),
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)),
            child: Stack(
              children: [
                for (final block in blocks)
                  Positioned(
                    left: block.left,
                    width: block.width,
                    top: block.lane * lane,
                    height: lane,
                    child: _block(z, block.order, block.width),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _block(ZV31 z, Order order, double width) {
    final end = endOf(order);
    final time = clockText(order.slot);
    final label = end != null && width >= 100 ? '$time–${clockText(end)}' : time;
    return Semantics(
      button: true,
      label: '$label ${order.serviceTitle}',
      child: Material(
        color: unassigned ? z.warningFg : z.primary,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          key: Key('calendar-block-${order.id}'),
          onTap: () => onOrder(order),
          borderRadius: BorderRadius.circular(8),
          child: Center(
            child: ExcludeSemantics(
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.2,
                child: Text(label, maxLines: 1, style: ZV31Text.captionStrong.copyWith(color: unassigned ? z.surface : z.onPrimary)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
