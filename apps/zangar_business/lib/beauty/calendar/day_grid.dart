import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../beauty_kit.dart';
import '../beauty_strings.dart';

/// One column of the day grid: a specialist, or the bookings nobody takes yet (`id` null).
class DayColumn {
  const DayColumn(this.id, this.name, this.visits, this.away);
  final String? id;
  final String name;
  final List<Appointment> visits;
  final List<TimeOff> away;
}

/// Hours of the day against specialists, as in the day reference.
class DayGrid extends StatelessWidget {
  const DayGrid({super.key, required this.day, required this.columns, required this.hours, required this.now, required this.open});
  final DateTime day;
  final List<DayColumn> columns;

  /// The salon's working hours of that weekday; null on a day off.
  final WorkingDay? hours;
  final DateTime now;
  final ValueChanged<Appointment> open;

  static const hourHeight = 52.0;
  static const _timeWidth = 40.0;
  static const _minColumn = 104.0;

  int _minutes(DateTime t) => t.difference(DateUtils.dateOnly(day)).inMinutes;

  /// Working hours widened so that no booking is cut off.
  (int, int) _bounds() {
    int hourOf(String v) => int.parse(v.substring(0, 2)) * 60 + int.parse(v.substring(3, 5));
    var from = hours == null ? 10 * 60 : hourOf(hours!.start);
    var to = hours == null ? 19 * 60 : hourOf(hours!.end);
    for (final c in columns) {
      for (final v in c.visits) {
        from = math.min(from, _minutes(v.start));
        to = math.max(to, _minutes(v.end));
      }
    }
    return (from ~/ 60, (to + 59) ~/ 60);
  }

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final (first, last) = _bounds();
    final height = (last - first) * hourHeight;
    double y(DateTime t) => ((_minutes(t) - first * 60) / 60 * hourHeight).clamp(0, height).toDouble();
    final line = BorderSide(color: z.outline.withValues(alpha: .6));
    return LayoutBuilder(builder: (context, size) {
      final free = size.maxWidth - _timeWidth - ZSpace.md * 2 - 2;
      final width = math.max(_minColumn, free / math.max(1, columns.length));
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, 88),
        child: DecoratedBox(
          decoration: BoxDecoration(color: z.card, border: Border.all(color: z.outline), borderRadius: BorderRadius.circular(16)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
              width: _timeWidth,
              child: Column(children: [
                const SizedBox(height: 28),
                for (var h = first; h < last; h++)
                  SizedBox(
                    height: hourHeight,
                    child: Text('$h:00', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: z.muted)),
                  ),
              ]),
            ),
            Expanded(
              child: SingleChildScrollView(
                key: const Key('day-grid-columns'),
                scrollDirection: Axis.horizontal,
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final column in columns)
                    Container(
                      key: Key('column-${column.id ?? 'none'}'),
                      width: width,
                      decoration: BoxDecoration(border: Border(left: line)),
                      child: Column(children: [
                        SizedBox(
                          height: 28,
                          child: Center(
                            child: Text(column.name,
                                maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.labelMedium),
                          ),
                        ),
                        SizedBox(
                          height: height,
                          child: Stack(children: [
                            for (var h = first; h < last; h++)
                              Positioned(
                                top: (h - first) * hourHeight,
                                left: 0,
                                right: 0,
                                child: Container(height: 1, color: line.color),
                              ),
                            for (final off in column.away)
                              Positioned(
                                top: y(off.from),
                                height: y(off.to) - y(off.from),
                                left: 2,
                                right: 2,
                                child: _Away(off),
                              ),
                            for (final (v, lane, lanes) in _lanes(column.visits))
                              Positioned(
                                top: y(v.start),
                                height: math.max(24, y(v.end) - y(v.start)),
                                left: 2 + lane * (width - 4) / lanes,
                                width: (width - 4) / lanes,
                                child: _Block(v, open),
                              ),
                            if (DateUtils.isSameDay(now, day) && _minutes(now) >= first * 60 && _minutes(now) <= last * 60)
                              Positioned(
                                top: y(now),
                                left: 0,
                                right: 0,
                                child: Container(height: 2, color: z.danger),
                              ),
                          ]),
                        ),
                      ]),
                    ),
                ]),
              ),
            ),
          ]),
        ),
      );
    });
  }

  /// Splits overlapping bookings of one column side by side.
  static List<(Appointment, int, int)> _lanes(List<Appointment> visits) {
    final result = <(Appointment, int, int)>[];
    var cluster = <(Appointment, int)>[];
    var ends = <DateTime>[];
    void flush() {
      result.addAll([for (final (v, lane) in cluster) (v, lane, ends.length)]);
      cluster = [];
      ends = [];
    }

    for (final v in [...visits]..sort((a, b) => a.start.compareTo(b.start))) {
      if (ends.isNotEmpty && ends.every((e) => !e.isAfter(v.start))) flush();
      final free = ends.indexWhere((e) => !e.isAfter(v.start));
      if (free < 0) {
        ends.add(v.end);
        cluster.add((v, ends.length - 1));
      } else {
        ends[free] = v.end;
        cluster.add((v, free));
      }
    }
    flush();
    return result;
  }
}

class _Block extends StatelessWidget {
  const _Block(this.visit, this.open);
  final Appointment visit;
  final ValueChanged<Appointment> open;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final colors = statusColors(context, visit.status);
    return Semantics(
      button: true,
      label: '${clock(visit.start)} ${visit.fullTitle}, ${s['s_${visit.status}']}',
      child: Padding(
        padding: const EdgeInsets.only(bottom: 2),
        child: Material(
          color: colors.bg,
          borderRadius: BorderRadius.circular(8),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: Key('block-${visit.id}'),
            onTap: () => open(visit),
            child: Container(
              decoration: BoxDecoration(border: Border(left: BorderSide(color: colors.fg, width: 3))),
              padding: const EdgeInsets.fromLTRB(5, 3, 3, 0),
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(text: '${visit.title}\n', style: const TextStyle(fontWeight: FontWeight.w700)),
                  TextSpan(text: clock(visit.start)),
                ]),
                overflow: TextOverflow.fade,
                style: TextStyle(color: colors.fg, fontSize: 11, height: 1.2),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Away extends StatelessWidget {
  const _Away(this.off);
  final TimeOff off;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: CustomPaint(
        painter: _Stripes(z.outline.withValues(alpha: .7)),
        child: Container(
          decoration: BoxDecoration(border: Border(left: BorderSide(color: z.muted, width: 3))),
          padding: const EdgeInsets.fromLTRB(5, 3, 3, 0),
          alignment: Alignment.topLeft,
          child: Text(off.reason ?? BeautyStrings.of(context)['absence'],
              overflow: TextOverflow.fade, style: TextStyle(color: z.muted, fontSize: 11, fontWeight: FontWeight.w600)),
        ),
      ),
    );
  }
}

class _Stripes extends CustomPainter {
  const _Stripes(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 3;
    for (var x = -size.height; x < size.width; x += 10) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), paint);
    }
  }

  @override
  bool shouldRepaint(_Stripes old) => old.color != color;
}
