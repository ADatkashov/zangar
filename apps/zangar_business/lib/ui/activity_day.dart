import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'strings.dart';

import '../orders/activity_intervals.dart';

class ActivityDay extends StatelessWidget {
  ActivityDay({super.key, required this.title, required this.window, required List<Order> orders, required this.onOpen})
    : occupying = orders.where((o) => o.status != OrderStatus.cancelled && o.status != OrderStatus.declined).toList();
  final String title;
  final WorkDay? window;
  final List<Order> occupying;
  final ValueChanged<Order> onOpen;
  late final intervals = window == null ? null : busyIntervals(occupying, _minutesOf(window!.start), _minutesOf(window!.end));
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _timelineCard(context, s),
        const SizedBox(height: ZSpace.md),
        _summaryTiles(context, s),
      ],
    );
  }

  static int _minutesOf(String hhmm) {
    final parts = hhmm.split(':');
    return int.parse(parts[0]) * 60 + int.parse(parts[1]);
  }

  static String _fmtMinutes(int minutes) {
    final h = (minutes ~/ 60).toString().padLeft(2, '0');
    final m = (minutes % 60).toString().padLeft(2, '0');
    return '$h:$m';
  }

  String _durLong(String lang, int minutes) {
    final h = minutes ~/ 60;
    final m = minutes % 60;
    return switch (lang) {
      'kk' =>
        h > 0 && m > 0
            ? '$h сағ $m мин'
            : h > 0
            ? '$h сағ'
            : '$m мин',
      'en' =>
        h > 0 && m > 0
            ? '$h h $m min'
            : h > 0
            ? (h == 1 ? '1 hour' : '$h hours')
            : '$m min',
      _ =>
        h > 0 && m > 0
            ? '$h ч $m мин'
            : h > 0
            ? '$h ${_hourWord(h)}'
            : '$m мин',
    };
  }

  String _durShort(String lang, int minutes) {
    final h = minutes ~/ 60;
    final m = minutes % 60;
    return switch (lang) {
      'kk' =>
        h > 0 && m > 0
            ? '$h сағ $m мин'
            : h > 0
            ? '$h сағ'
            : '$m мин',
      'en' =>
        h > 0 && m > 0
            ? '$h h $m min'
            : h > 0
            ? '$h h'
            : '$m min',
      _ =>
        h > 0 && m > 0
            ? '$h ч $m мин'
            : h > 0
            ? '$h ч'
            : '$m мин',
    };
  }

  String _hourWord(int h) => h % 10 == 1 && h % 100 != 11
      ? 'час'
      : h % 10 >= 2 && h % 10 <= 4 && (h % 100 < 10 || h % 100 >= 20)
      ? 'часа'
      : 'часов';

  String _ordersWord(Strings s, int n) {
    if (s.lang == 'kk') return s['activityOrder1'];
    if (s.lang == 'en') return n == 1 ? s['activityOrder1'] : s['activityOrder2'];
    return n % 10 == 1 && n % 100 != 11
        ? s['activityOrder1']
        : n % 10 >= 2 && n % 10 <= 4 && (n % 100 < 10 || n % 100 >= 20)
        ? s['activityOrder2']
        : s['activityOrder5'];
  }

  Widget _timelineCard(BuildContext context, Strings s) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);

    final segments = <Widget>[];
    if (intervals != null) {
      final start = _minutesOf(window!.start);
      final end = _minutesOf(window!.end);
      final (:busy, :known) = intervals!;
      var cursor = start;
      final freeBefore = <(int, int)>[];
      for (final interval in busy) {
        if (interval.$1 > cursor) freeBefore.add((cursor, interval.$1));
        cursor = interval.$2 > cursor ? interval.$2 : cursor;
      }
      if (end > cursor) freeBefore.add((cursor, end));
      final gaps = [
        for (final g in freeBefore)
          if (g.$2 - g.$1 >= 15) g,
      ];
      // Merge busy + gaps back into chronological segment order.
      final items = <(int, int, Order?)>[
        for (final o in occupying)
          if (o.slotMinutes != null) (o.slot.hour * 60 + o.slot.minute, (o.slot.hour * 60 + o.slot.minute) + o.slotMinutes!, o),
        for (final g in gaps) (g.$1, g.$2, null),
      ]..sort((a, b) => a.$1.compareTo(b.$1));
      for (final item in items) {
        // Ref 53 timeline is time-proportional: ~36dp per hour at capture scale.
        final height = ((item.$2 - item.$1) / 60 * 36).clamp(38.0, 220.0);
        segments.add(
          _segmentRow(
            context,
            s,
            _fmtMinutes(item.$1),
            item.$3 == null
                ? _freeBlock(context, s, item.$1, item.$2 - item.$1, height)
                : _orderBlock(context, s, item.$3!, item.$1, item.$2, height),
          ),
        );
      }
      if (!known && occupying.isNotEmpty) {
        // Orders without a duration snapshot render as start-only blocks.
        for (final o in occupying) {
          if (o.slotMinutes == null) {
            segments.add(
              _segmentRow(
                context,
                s,
                _fmtMinutes(o.slot.hour * 60 + o.slot.minute),
                _orderBlock(context, s, o, o.slot.hour * 60 + o.slot.minute, null),
              ),
            );
          }
        }
      }
    } else {
      for (final o in occupying) {
        final from = o.slot.hour * 60 + o.slot.minute;
        segments.add(
          _segmentRow(
            context,
            s,
            _fmtMinutes(from),
            _orderBlock(context, s, o, from, o.slotMinutes == null ? null : from + o.slotMinutes!),
          ),
        );
      }
    }

    return ZCard(
      key: const Key('activity-timeline'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            key: const Key('activity-timeline-title'),
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: ZSpace.sm),
          if (segments.isEmpty)
            Text(
              s['employeeActivityEmptyDay'],
              key: const Key('activity-empty-day'),
              style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted),
            )
          else
            for (final segment in segments) segment,
        ],
      ),
    );
  }

  Widget _segmentRow(BuildContext context, Strings s, String gutter, Widget child) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 44,
            child: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(gutter, style: theme.textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).muted)),
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }

  Widget _orderBlock(BuildContext context, Strings s, Order order, int from, int? to, [double? height]) {
    final theme = Theme.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final range = to == null ? _fmtMinutes(from) : '${_fmtMinutes(from)} – ${_fmtMinutes(to)}';
    final block = Material(
      color: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EEFB),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: Key('activity-order-${order.id}'),
        borderRadius: BorderRadius.circular(14),
        onTap: () => onOpen(order),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm, vertical: 10),
          child: Row(
            children: [
              const Icon(Icons.handyman_outlined, color: Color(0xFF7025EF), size: 22),
              const SizedBox(width: ZSpace.sm),
              Expanded(
                child: Column(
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
                        const Icon(Icons.location_on_outlined, size: 14, color: Color(0xFF7025EF)),
                        const SizedBox(width: 2),
                        Flexible(
                          child: Text(
                            order.address,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Text(
                range,
                key: Key('activity-block-time-${order.id}'),
                style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(width: 2),
              const Icon(Icons.chevron_right, color: Color(0xFF7025EF)),
            ],
          ),
        ),
      ),
    );
    return height == null ? block : SizedBox(height: height, child: block);
  }

  Widget _freeBlock(BuildContext context, Strings s, int start, int minutes, [double? height]) {
    final theme = Theme.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      key: Key('activity-free-$start'),
      height: height,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: ZSpace.sm),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF14301F) : const Color(0xFFE9F9EF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF34C759)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.add, color: Color(0xFF2E9E4F), size: 18),
          const SizedBox(width: ZSpace.xs),
          Flexible(
            child: Text(
              '${s['activityFree']} (${_durLong(s.lang, minutes)})',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(color: const Color(0xFF2E9E4F), fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryTiles(BuildContext context, Strings s) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final orders = occupying;
    int? freeMinutes;
    int? loadPct;
    if (intervals != null) {
      final start = _minutesOf(window!.start);
      final end = _minutesOf(window!.end);
      final (:busy, :known) = intervals!;
      if (known && end > start) {
        final busyMinutes = busy.fold<int>(0, (sum, interval) => sum + (interval.$2 - interval.$1));
        freeMinutes = (end - start) - busyMinutes;
        loadPct = ((busyMinutes * 100) / (end - start)).round();
      }
    }
    Widget tile(String key, Widget icon, String value, String label, {Widget? leading}) => Expanded(
      child: Container(
        key: Key(key),
        padding: const EdgeInsets.all(ZSpace.sm),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: colors.outline),
        ),
        child: Row(
          children: [
            leading ?? icon,
            const SizedBox(width: ZSpace.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    key: Key('$key-value'),
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return Row(
      children: [
        tile(
          'activity-summary-orders',
          const Icon(Icons.work_outline, color: Color(0xFF7025EF), size: 28),
          '${orders.length}',
          _ordersWord(s, orders.length),
        ),
        const SizedBox(width: ZSpace.sm),
        tile(
          'activity-summary-free',
          const Icon(Icons.schedule_outlined, color: Color(0xFF2E9E4F), size: 28),
          freeMinutes == null ? '—' : _durShort(s.lang, freeMinutes),
          s['activityFreeLabel'],
        ),
        const SizedBox(width: ZSpace.sm),
        tile(
          'activity-summary-load',
          const SizedBox.shrink(),
          loadPct == null ? '—' : '$loadPct%',
          s['activityLoad'],
          leading: SizedBox(
            width: 40,
            height: 40,
            child: CustomPaint(painter: _DonutPainter(loadPct ?? 0, const Color(0xFF7025EF), colors.skeleton)),
          ),
        ),
      ],
    );
  }
}

class _DonutPainter extends CustomPainter {
  const _DonutPainter(this.fractionPct, this.color, this.track);

  final int fractionPct;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final stroke = size.width * 0.18;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    paint.color = track;
    canvas.drawArc(rect.deflate(stroke / 2), 0, size.shortestSide == 0 ? 0 : 6.283185307, false, paint);
    paint.color = color;
    final sweep = 6.283185307 * (fractionPct.clamp(0, 100) / 100);
    canvas.drawArc(rect.deflate(stroke / 2), -1.570796327, sweep, false, paint);
  }

  @override
  bool shouldRepaint(_DonutPainter old) => old.fractionPct != fractionPct || old.color != color || old.track != track;
}
