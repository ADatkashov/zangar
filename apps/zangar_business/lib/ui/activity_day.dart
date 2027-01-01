import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/activity_intervals.dart';
import '../orders/models.dart';
import 'order_presentation.dart' show statusLabel;
import 'specialist_presentation.dart';
import 'strings.dart';
import 'team_v31.dart';

String activityClock(int minutes) => '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

/// One booking of the busy calendar (BZ-V3-081): state circle, service and time.
class ActivityOrderRow extends StatelessWidget {
  const ActivityOrderRow({super.key, required this.order, required this.onTap});
  final Order order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final from = order.slot.hour * 60 + order.slot.minute;
    final duration = order.slotMinutes;
    final current = order.status == OrderStatus.inProgress;
    final (icon, color) = switch (order.status) {
      OrderStatus.completed => (Icons.check_circle, z.primary),
      OrderStatus.inProgress => (Icons.radio_button_checked, z.primary),
      OrderStatus.cancelled || OrderStatus.declined => (Icons.cancel_outlined, z.inkMuted),
      _ => (Icons.radio_button_unchecked, z.inkMuted),
    };
    final title = Text(order.serviceTitle, style: (current ? ZV31Text.bodyStrong : ZV31Text.body).copyWith(color: z.ink));
    final time = Text(
      duration == null ? activityClock(from) : '${activityClock(from)} – ${activityClock(from + duration)}',
      key: Key('activity-block-time-${order.id}'),
      style: ZV31Text.caption.copyWith(color: z.inkMuted),
    );
    // Narrow or large text: the time moves under the title.
    final roomy = MediaQuery.sizeOf(context).width / MediaQuery.textScalerOf(context).scale(1) >= 340;
    return InkWell(
      key: Key('activity-order-${order.id}'),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              Icon(icon, size: 24, color: color, semanticLabel: statusLabel(s, order.status)),
              const SizedBox(width: 12),
              Expanded(
                child: roomy ? title : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [title, time]),
              ),
              if (roomy) ...[const SizedBox(width: 8), time],
            ],
          ),
        ),
      ),
    );
  }
}

/// The selected day: bookings and the free gaps between them, then orders, free time and load.
/// A figure the server data cannot give is shown as «—».
class ActivityDay extends StatelessWidget {
  ActivityDay({super.key, required this.title, required this.window, required List<Order> orders, required this.onOpen})
    : occupying = orders.where((o) => o.status != OrderStatus.cancelled && o.status != OrderStatus.declined).toList();
  final String title;
  final WorkDay? window;
  final List<Order> occupying;
  final ValueChanged<Order> onOpen;

  static int _minutesOf(String hhmm) {
    final parts = hhmm.split(':');
    return int.parse(parts[0]) * 60 + int.parse(parts[1]);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    final day = window;
    final range = day == null ? null : (_minutesOf(day.start), _minutesOf(day.end));
    final segments = daySegments(occupying, range);
    int? freeMinutes;
    int? loadPct;
    if (range != null && range.$2 > range.$1) {
      final (:busy, :known) = busyIntervals(occupying, range.$1, range.$2);
      if (known) {
        final busyMinutes = busy.fold<int>(0, (sum, i) => sum + (i.$2 - i.$1));
        freeMinutes = range.$2 - range.$1 - busyMinutes;
        loadPct = (busyMinutes * 100 / (range.$2 - range.$1)).round();
      }
    }
    final free = freeMinutes;
    return Column(
      key: const Key('activity-timeline'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, key: const Key('activity-timeline-title'), style: ZV31Text.subtitle.copyWith(color: z.ink)),
        const SizedBox(height: 4),
        if (segments.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(s['employeeActivityEmptyDay'], key: const Key('activity-empty-day'), style: muted),
          ),
        for (final segment in segments)
          if (segment.free)
            Padding(
              key: Key('activity-free-${segment.from}'),
              padding: const EdgeInsets.fromLTRB(36, 8, 0, 8),
              child: Text(
                '${s['activityFree']} (${activityDuration(s.lang, segment.to - segment.from)})',
                style: ZV31Text.caption.copyWith(color: z.successFg),
              ),
            )
          else
            for (final order in segment.orders) ActivityOrderRow(order: order, onTap: () => onOpen(order)),
        if (free != null) const SizedBox(height: 16),
        if (free != null) TeamMetricRow([
          TeamMetric(
            key: const Key('activity-summary-orders'),
            label: activityOrdersWord(s, occupying.length),
            value: '${occupying.length}',
            valueKey: const Key('activity-summary-orders-value'),
          ),
          TeamMetric(
            key: const Key('activity-summary-free'),
            label: s['activityFreeLabel'],
            value: activityDuration(s.lang, free, compact: true),
            valueKey: const Key('activity-summary-free-value'),
          ),
          TeamMetric(
            key: const Key('activity-summary-load'),
            label: s['activityLoad'],
            value: loadPct == null ? '—' : '$loadPct%',
            valueKey: const Key('activity-summary-load-value'),
          ),
        ]),
      ],
    );
  }
}
