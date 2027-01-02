import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart' show formatDayLong, monthLabel, weekdayShort;
import 'kit.dart';
import 'strings.dart';
import 'v2.dart';
import 'visit_card.dart';
import 'workspaces.dart';

/// «Календарь»: the working calendar by day or week.
class BeautyCalendarTab extends StatefulWidget {
  const BeautyCalendarTab({super.key, required this.beauty});
  final BeautyWorkspace beauty;

  @override
  State<BeautyCalendarTab> createState() => _BeautyCalendarTabState();
}

class _BeautyCalendarTabState extends State<BeautyCalendarTab> {
  bool _week = false;
  DateTime _day = dateOf(CityTime.now());

  void _shift(int weeks) => setState(() => _day = DateTime(_day.year, _day.month, _day.day + 7 * weeks));

  @override
  Widget build(BuildContext context) {
    // A week before the default history window is read on its own.
    final monday = weekStart(_day);
    final now = CityTime.now();
    final floor = DateTime(now.year, now.month, now.day - BeautyProApi.historyDays);
    final from = monday.isBefore(floor) ? monday : null;
    return BeautyLoad<List<Appointment>>(
      key: ValueKey(from),
      load: () => widget.beauty.api.appointments(
        from: from,
        to: from == null ? null : DateTime(from.year, from.month, from.day + 6),
      ),
      changes: widget.beauty.changes,
      builder: (context, all, _) => _body(context, all),
    );
  }

  Widget _body(BuildContext context, List<Appointment> all) {
    final s = BeautyStrings.of(context);
    final monday = weekStart(_day);
    final days = [for (var i = 0; i < 7; i++) DateTime(monday.year, monday.month, monday.day + i)];
    return BeautyList(
      children: [
        _monthRow(s),
        _WeekStrip(days: days, selected: _day, visits: all, onSelected: (d) => setState(() => _day = d)),
        if (_week) ..._weekList(s, days, all) else ..._dayList(s, all),
      ],
    );
  }

  Widget _monthRow(BeautyStrings s) => Row(
    children: [
      Expanded(child: V2Heading(monthLabel(s.lang, _day))),
      IconButton(
        key: const Key('week-prev'),
        tooltip: s['prevWeek'],
        onPressed: () => _shift(-1),
        icon: const Icon(Icons.chevron_left),
      ),
      IconButton(
        key: const Key('week-next'),
        tooltip: s['nextWeek'],
        onPressed: () => _shift(1),
        icon: const Icon(Icons.chevron_right),
      ),
      TextButton(
        key: const Key('calendar-mode'),
        onPressed: () => setState(() => _week = !_week),
        child: Text(s[_week ? 'day' : 'week']),
      ),
    ],
  );

  List<Widget> _dayList(BeautyStrings s, List<Appointment> all) {
    final visits = visitsOn(all, _day);
    return [
      V2Section(s['visitsOnDay'].replaceAll('{d}', formatDayLong(s.lang, _day))),
      if (visits.isEmpty) V2Empty(s['noVisitsDay']),
      for (final v in visits) _TimelineRow(beauty: widget.beauty, visit: v),
    ];
  }

  List<Widget> _weekList(BeautyStrings s, List<DateTime> days, List<Appointment> all) {
    final out = <Widget>[];
    for (final d in days) {
      final visits = visitsOn(all, d);
      if (visits.isEmpty) continue;
      out.add(V2Section(dayLabel(s.lang, d)));
      out.addAll([for (final v in visits) _TimelineRow(beauty: widget.beauty, visit: v)]);
    }
    return out.isEmpty ? [const SizedBox(height: 14), V2Empty(s['noVisitsWeek'])] : out;
  }
}

/// Start time on the left, the visit card with the accent bar on the right.
class _TimelineRow extends StatelessWidget {
  const _TimelineRow({required this.beauty, required this.visit});
  final BeautyWorkspace beauty;
  final Appointment visit;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final z = ZangarColors.of(context);
    final small = TextStyle(fontSize: 12, color: z.muted);
    final client = beauty.api.clientOf(visit.id)?.name;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 46),
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(clock(visit.start), style: small),
            ),
          ),
          Expanded(
            child: V2Card(
              key: Key('block-${visit.id}'),
              padding: EdgeInsets.zero,
              onTap: () => openVisit(context, beauty, visit.id),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(left: BorderSide(color: z.primary, width: 4)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(13),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        visit.fullTitle,
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: z.ink),
                      ),
                      Text([?client, '${clock(visit.start)}–${clock(visit.end)}'].join(' · '), style: small),
                      const SizedBox(height: 6),
                      V2Chip(s.status(visit.status), visitColors(context, visit.status)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Monday to Sunday with the number of visits of each day.
class _WeekStrip extends StatelessWidget {
  const _WeekStrip({required this.days, required this.selected, required this.visits, required this.onSelected});
  final List<DateTime> days;
  final DateTime selected;
  final List<Appointment> visits;
  final ValueChanged<DateTime> onSelected;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.2,
    child: Row(
      children: [
        for (final (i, d) in days.indexed) ...[
          if (i > 0) const SizedBox(width: 5),
          Expanded(child: _cell(context, d, visitsOn(visits, d).length)),
        ],
      ],
    ),
  );

  Widget _cell(BuildContext context, DateTime d, int count) {
    final s = BeautyStrings.of(context);
    final z = ZangarColors.of(context);
    final on = d == selected;
    return Semantics(
      selected: on,
      button: true,
      child: Material(
        color: on ? z.primary : z.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: on ? z.primary : z.outline),
        ),
        child: InkWell(
          key: Key('day-${d.day}'),
          borderRadius: BorderRadius.circular(12),
          onTap: () => onSelected(d),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              children: [
                Text(
                  weekdayShort(s.lang, d.weekday),
                  style: TextStyle(fontSize: 11, color: on ? z.onPrimary : z.muted),
                ),
                Text(
                  '${d.day}',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: on ? z.onPrimary : z.ink),
                ),
                Text(count == 0 ? '—' : '$count', style: TextStyle(fontSize: 11, color: on ? z.onPrimary : z.muted)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
