import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../beauty_kit.dart';
import '../beauty_strings.dart';

/// One lane of the day: a specialist, or the bookings nobody takes yet (`id` null).
class DayColumn {
  const DayColumn(this.id, this.name, this.visits, this.away);
  final String? id;
  final String name;
  final List<Appointment> visits;
  final List<TimeOff> away;
}

/// The day as one time line per specialist, as in the V3.1 day frame.
class DayGrid extends StatelessWidget {
  const DayGrid({super.key, required this.day, required this.columns, required this.hours, required this.open, this.onName});
  final DateTime day;
  final List<DayColumn> columns;

  /// The salon's working hours of that weekday; null on a day off.
  final WorkingDay? hours;
  final ValueChanged<Appointment> open;

  /// A tapped specialist name narrows the screen to that specialist.
  final ValueChanged<String>? onName;

  static const _lane = 36.0;

  int _minutes(DateTime t) => t.difference(DateUtils.dateOnly(day)).inMinutes;

  /// Working hours widened to whole hours so that no booking is cut off.
  (int, int) _bounds() {
    int hourOf(String v) => int.parse(v.substring(0, 2)) * 60 + int.parse(v.substring(3, 5));
    var from = hours == null ? 9 * 60 : hourOf(hours!.start);
    var to = hours == null ? 21 * 60 : hourOf(hours!.end);
    for (final c in columns) {
      for (final v in c.visits) {
        from = math.min(from, _minutes(v.start));
        to = math.max(to, _minutes(v.end));
      }
    }
    return (from ~/ 60 * 60, (to + 59) ~/ 60 * 60);
  }

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final (first, last) = _bounds();
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        for (var i = 0; i <= 4; i++) Text('${(first + (last - first) * i ~/ 4) ~/ 60}'.padLeft(2, '0'), style: muted),
      ]),
      for (final column in columns)
        Column(key: Key('column-${column.id ?? 'none'}'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          InkWell(
            onTap: column.id == null || onName == null ? null : () => onName!(column.id!),
            child: Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 2),
              child: Row(children: [
                Flexible(child: Text(column.name, style: ZV31Text.captionStrong.copyWith(color: z.ink))),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    [
                      if (column.id == null) '${column.visits.length}',
                      {for (final v in column.visits) v.title.toLowerCase()}.join(', '),
                    ].where((t) => t.isNotEmpty).join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: column.id == null ? muted.copyWith(color: z.warningFg) : muted,
                  ),
                ),
              ]),
            ),
          ),
          _Line(column: column, first: first, last: last, minutes: _minutes, open: open),
        ]),
    ]);
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.column, required this.first, required this.last, required this.minutes, required this.open});
  final DayColumn column;
  final int first;
  final int last;
  final int Function(DateTime) minutes;
  final ValueChanged<Appointment> open;

  /// Overlapping bookings go on their own rows.
  List<(Appointment, int)> _rows() {
    final ends = <DateTime>[];
    final placed = <(Appointment, int)>[];
    for (final v in [...column.visits]..sort((a, b) => a.start.compareTo(b.start))) {
      var row = ends.indexWhere((e) => !e.isAfter(v.start));
      if (row < 0) {
        ends.add(v.end);
        row = ends.length - 1;
      } else {
        ends[row] = v.end;
      }
      placed.add((v, row));
    }
    return placed;
  }

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final placed = _rows();
    final rows = placed.fold(1, (n, p) => math.max(n, p.$2 + 1));
    final height = rows * DayGrid._lane;
    return LayoutBuilder(builder: (context, size) {
      double x(DateTime t) => ((minutes(t) - first) / (last - first) * size.maxWidth).clamp(0, size.maxWidth).toDouble();
      double span(DateTime from, DateTime to) => math.max(46, x(to) - x(from));
      return Container(
        height: height,
        decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusTag)),
        child: Stack(children: [
          for (final off in column.away)
            Positioned(
              left: x(off.from),
              width: span(off.from, off.to),
              top: 0,
              bottom: 0,
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(color: z.disabledBg, borderRadius: BorderRadius.circular(z.radiusTag)),
                child: Text(off.reason ?? BeautyStrings.of(context)['absence'],
                    maxLines: 1, overflow: TextOverflow.clip, style: ZV31Text.micro.copyWith(color: z.inkMuted)),
              ),
            ),
          for (final (v, row) in placed)
            Positioned(
              left: math.min(x(v.start), size.maxWidth - span(v.start, v.end)),
              width: span(v.start, v.end),
              top: row * DayGrid._lane,
              height: DayGrid._lane,
              child: _Block(v, open),
            ),
        ]),
      );
    });
  }
}

class _Block extends StatelessWidget {
  const _Block(this.visit, this.open);
  final Appointment visit;
  final ValueChanged<Appointment> open;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final z = ZV31.of(context);
    final (bg, fg) = switch (visit.status) {
      'completed' || 'no_show' => (z.inkMuted, z.surface),
      _ when visit.specialistId == null => (z.warningFg, z.surface),
      'pending' => (z.accent, z.surface),
      _ => (z.primary, z.onPrimary),
    };
    return Semantics(
      button: true,
      label: '${clock(visit.start)} ${visit.fullTitle}, ${s['s_${visit.status}']}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 1),
        child: Material(
          color: bg,
          borderRadius: BorderRadius.circular(z.radiusTag),
          child: InkWell(
            key: Key('block-${visit.id}'),
            onTap: () => open(visit),
            child: Center(
              child: Text(clock(visit.start),
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  textScaler: TextScaler.noScaling,
                  style: ZV31Text.microStrong.copyWith(color: fg)),
            ),
          ),
        ),
      ),
    );
  }
}
