import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../beauty_kit.dart';
import '../beauty_strings.dart';
import '../booking_screen.dart';
import '../time_off_sheet.dart';
import '../walk_in_screen.dart';
import 'agenda.dart';
import 'calendar_model.dart';
import 'day_grid.dart';
import 'period_views.dart';

class _Data {
  const _Data(this.visits, this.masters, this.hours, this.away);
  final AppointmentList visits;
  final List<Specialist> masters;
  final List<WorkingDay> hours;
  final Map<String, List<TimeOff>> away;
}

/// The calendar: the day's timeline, the day by specialist, or the month.
class CalendarTab extends StatefulWidget {
  const CalendarTab({super.key, required this.api, this.actions = const []});
  final BeautyApi api;
  final List<Widget> actions;

  @override
  State<CalendarTab> createState() => _CalendarTabState();
}

class _CalendarTabState extends State<CalendarTab> {
  CalendarView _view = CalendarView.agenda;
  DateTime _day = DateUtils.dateOnly(CityTime.now());
  String? _master;
  int _revision = 0;
  _Data? _data;

  Future<_Data> _load() async {
    final range = viewRange(_view, _day);
    final results = await Future.wait<Object>([
      widget.api.appointmentList(from: range.start, to: range.end),
      widget.api.specialists(),
      widget.api.schedule(),
    ]);
    final visits = results[0] as AppointmentList;
    final all = results[1] as List<Specialist>;
    final hours = results[2] as List<WorkingDay>;
    final masters = [for (final m in all) if (m.active) m];
    final away = await Future.wait([for (final m in masters) widget.api.timeOffs(m.id)]);
    return _data = _Data(visits, masters, hours, {for (final (i, m) in masters.indexed) m.id: away[i]});
  }

  void _step(int by) => setState(() {
        _day = _view == CalendarView.month ? DateTime(_day.year, _day.month + by) : DateUtils.addDaysToDate(_day, by * 7);
      });

  Future<void> _open(String id) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookingScreen(api: widget.api, id: id)));
    if (mounted) setState(() => _revision++);
  }

  Future<void> _block() async {
    final masters = _data?.masters ?? const <Specialist>[];
    if (masters.isEmpty) return;
    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => TimeOffSheet(api: widget.api, specialistId: _master, masters: masters, day: _day),
    );
    if ((added ?? false) && mounted) setState(() => _revision++);
  }

  Future<void> _addVisit() async {
    final added = await Navigator.of(context)
        .push(MaterialPageRoute<bool>(builder: (_) => WalkInScreen(api: widget.api, day: _day)));
    if ((added ?? false) && mounted) setState(() => _revision++);
  }

  String _viewName(BeautyStrings s, CalendarView view) => switch (view) {
        CalendarView.agenda => s['agenda'],
        CalendarView.masters => s['byMaster'],
        CalendarView.month => s['month'],
      };

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final range = viewRange(_view, _day);
    return BeautyPage(
      title: s['navCalendar'],
      actions: widget.actions,
      body: BeautyLoad<_Data>(
        key: ValueKey('${range.start}-${range.end}-$_revision'),
        load: _load,
        builder: (context, data, _) => _body(context, s, data),
      ),
    );
  }

  Widget _body(BuildContext context, BeautyStrings s, _Data data) {
    final material = MaterialLocalizations.of(context);
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    final filter = BookingFilter(masters: {?_master});
    final visits = data.visits.items;
    int count(DateTime d) => busyCount(visits, d, filter);
    final drawn = onDay(visits, _day, filter).where(occupies).toList();
    final shown = [for (final m in data.masters) if (_master == null || m.id == _master) m];
    final end = DateUtils.addDaysToDate(_day, 1);
    List<TimeOff> awayOf(String id) =>
        [for (final off in data.away[id] ?? const <TimeOff>[]) if (off.from.isBefore(end) && off.to.isAfter(_day)) off];

    final monthRow = Row(children: [
      IconButton(key: const Key('calendar-prev'), tooltip: s['previous'], onPressed: () => _step(-1), icon: const Icon(Icons.chevron_left)),
      Expanded(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(capitalized(material.formatMonthYear(_day)), style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        ),
      ),
      IconButton(key: const Key('calendar-next'), tooltip: s['next'], onPressed: () => _step(1), icon: const Icon(Icons.chevron_right)),
      PopupMenuButton<CalendarView>(
        key: const Key('calendar-view'),
        initialValue: _view,
        onSelected: (v) => setState(() => _view = v),
        itemBuilder: (_) => [
          for (final v in CalendarView.values)
            PopupMenuItem(key: Key('view-${v.name}'), value: v, child: Text(_viewName(s, v))),
        ],
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(children: [
            BeautyChip(_viewName(s, _view), ZStatusColors(fg: z.primary, bg: z.primaryContainer)),
            Icon(Icons.expand_more, size: 18, color: z.primary),
          ]),
        ),
      ),
    ]);

    final head = <Widget>[
      monthRow,
      if (_view == CalendarView.month)
        MonthGrid(range: viewRange(_view, _day), selected: _day, count: count, onSelect: (d) => setState(() => _day = d))
      else
        WeekStrip(from: weekStart(_day), selected: _day, count: count, onSelect: (d) => setState(() => _day = d)),
      if (data.masters.length > 1)
        BeautyPills(
          labels: [s['fAll'], for (final m in data.masters) m.name.split(' ').first],
          selected: data.masters.indexWhere((m) => m.id == _master) + 1,
          onSelected: (i) => setState(() => _master = i == 0 ? null : data.masters[i - 1].id),
        ),
      if (data.visits.truncated) BeautyNote(s['truncated'], warning: true),
      SectionTitle('${s['dayBookings']} ${material.formatShortMonthDay(_day)}'),
      if (data.hours.every((h) => h.weekday != _day.weekday)) Text(s['dayOff'], style: t.bodySmall?.copyWith(color: z.muted)),
    ];
    final blockButton = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      FilledButton.icon(key: const Key('add-visit'), onPressed: _addVisit, icon: const Icon(Icons.add), label: Text(s['addVisit'])),
      if (data.masters.isNotEmpty) ...[
        const SizedBox(height: ZSpace.sm),
        FilledButton.tonalIcon(key: const Key('block-time'), onPressed: _block, icon: const Icon(Icons.block), label: Text(s['addBreak'])),
      ],
    ]);

    if (_view == CalendarView.masters) {
      final known = {for (final m in data.masters) m.id};
      final loose = drawn.where((v) => !known.contains(v.specialistId)).toList();
      final columns = [
        if (loose.isNotEmpty) DayColumn(null, s['unassigned'], loose, const []),
        for (final m in shown)
          DayColumn(m.id, m.name.split(' ').first, drawn.where((v) => v.specialistId == m.id).toList(), awayOf(m.id)),
      ];
      return ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.symmetric(vertical: ZSpace.sm), children: [
        for (final w in head) Padding(padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.sm), child: w),
        if (columns.isNotEmpty)
          DayGrid(
            day: _day,
            columns: columns,
            hours: data.hours.where((h) => h.weekday == _day.weekday).firstOrNull,
            now: CityTime.now(),
            open: (v) => _open(v.id),
          ),
        Padding(padding: const EdgeInsets.all(ZSpace.md), child: blockButton),
      ]);
    }
    return BeautyList(children: [
      ...head,
      Agenda(
        visits: drawn,
        away: [for (final m in shown) for (final off in awayOf(m.id)) (m.name, off)],
        open: (v) => _open(v.id),
      ),
      blockButton,
    ]);
  }
}
