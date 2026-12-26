import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/activity_intervals.dart';
import '../orders/models.dart';
import 'biz_chrome.dart' show serviceGlyph;
import 'biz_colors.dart';
import 'specialist_presentation.dart';
import 'strings.dart';

const _green = Color(0xFF2E9E4F);

String activityClock(int minutes) => '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

/// Ref 53 time axis: hour labels on the left, bookings and free slots placed by their
/// real start. Heights follow the duration, but a slice never gets smaller than its
/// text needs; hour labels are interpolated through the same scale.
class ActivityTimeline extends StatelessWidget {
  const ActivityTimeline({super.key, required this.segments, required this.onOpen});
  final List<DaySegment> segments;
  final ValueChanged<Order> onOpen;

  static const double _hourHeight = 34;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, box) {
        // Narrow or large text: the time range moves under the address.
        final stacked = box.maxWidth < 340 || scaler.scale(10) > 13;
        final orderHeight = scaler.scale(stacked ? 80 : 54);
        final freeHeight = scaler.scale(34);
        final tops = <double>[8];
        for (final segment in segments) {
          var height = (segment.to - segment.from) / 60 * _hourHeight;
          if (segment.orders.isNotEmpty) height = math.max(height, orderHeight * segment.orders.length);
          if (segment.free) height = math.max(height, freeHeight);
          tops.add(tops.last + height);
        }
        double yOf(int minute) {
          for (var i = 0; i < segments.length; i++) {
            final segment = segments[i];
            if (minute < segment.to) {
              final span = segment.to - segment.from;
              return tops[i] + (tops[i + 1] - tops[i]) * (minute - segment.from) / span;
            }
          }
          return tops.last;
        }

        final first = segments.first.from;
        final last = segments.last.to;
        final gutter = scaler.scale(44);
        final line = colors.outline.withValues(alpha: 0.6);
        return SizedBox(
          height: tops.last + scaler.scale(10),
          child: Stack(
            children: [
              for (var minute = first; minute <= last; minute += 60)
                Positioned(
                  top: yOf(minute) - scaler.scale(8),
                  left: 0,
                  child: Text(activityClock(minute), style: theme.textTheme.bodySmall?.copyWith(color: colors.muted)),
                ),
              for (final edge in [yOf(first), tops.last])
                Positioned(top: edge, left: gutter, right: 0, child: Divider(height: 1, color: line)),
              for (var i = 0; i < segments.length; i++)
                if (segments[i].free || segments[i].orders.isNotEmpty)
                  Positioned(
                    top: tops[i] + 2,
                    left: gutter,
                    right: 0,
                    height: tops[i + 1] - tops[i] - 4,
                    child: segments[i].free
                        ? _freeBlock(context, s, segments[i])
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final order in segments[i].orders) Expanded(child: _orderBlock(context, order, stacked)),
                            ],
                          ),
                  ),
            ],
          ),
        );
      },
    );
  }

  Widget _orderBlock(BuildContext context, Order order, bool stacked) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final from = order.slot.hour * 60 + order.slot.minute;
    final duration = order.slotMinutes;
    final time = Text(
      duration == null ? activityClock(from) : '${activityClock(from)} – ${activityClock(from + duration)}',
      key: Key('activity-block-time-${order.id}'),
      maxLines: 1,
      style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
    );
    return Material(
      color: dark ? BizColors.brandSurfaceDark : const Color(0xFFEDE5FF),
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('activity-order-${order.id}'),
        onTap: () => onOpen(order),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm, vertical: 4),
          child: Row(
            children: [
              Icon(serviceGlyph(order.serviceTitle), color: BizColors.brand, size: 24),
              const SizedBox(width: ZSpace.sm),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      order.serviceTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    Row(
                      children: [
                        const Icon(Icons.location_on_outlined, size: 14, color: BizColors.brand),
                        const SizedBox(width: 2),
                        Flexible(
                          child: Text(order.address, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
                        ),
                      ],
                    ),
                    if (stacked) time,
                  ],
                ),
              ),
              if (!stacked) ...[const SizedBox(width: ZSpace.xs), time],
              const Icon(Icons.chevron_right, color: BizColors.brand),
            ],
          ),
        ),
      ),
    );
  }

  /// Not a button: the partner cannot create a booking, so no «+» as in the mock.
  Widget _freeBlock(BuildContext context, Strings s, DaySegment segment) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return CustomPaint(
      key: Key('activity-free-${segment.from}'),
      foregroundPainter: const _DashedBorderPainter(Color(0xFF34C759), 12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: dark ? const Color(0xFF14301F) : const Color(0xFFE9F9EF),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.schedule_outlined, color: _green, size: 18),
              const SizedBox(width: ZSpace.xs),
              Flexible(
                child: Text(
                  '${s['activityFree']} (${activityDuration(s.lang, segment.to - segment.from)})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(color: _green, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter(this.color, this.radius);
  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRRect(RRect.fromRectAndRadius((Offset.zero & size).deflate(0.5), Radius.circular(radius)));
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = color;
    for (final metric in path.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += 7) {
        canvas.drawPath(metric.extractPath(at, at + 4), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter old) => old.color != color || old.radius != radius;
}
