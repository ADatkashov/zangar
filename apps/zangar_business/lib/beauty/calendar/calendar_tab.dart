import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../beauty_kit.dart';
import '../beauty_strings.dart';
import '../booking_row.dart';
import '../booking_screen.dart';
import '../time_off_sheet.dart';
import 'calendar_model.dart';
import 'day_grid.dart';
import 'filters_sheet.dart';
import 'history_screen.dart';
import 'period_views.dart';

class _Data {
  const _Data(this.visits, this.masters, this.hours, this.away);
  final AppointmentList visits;
  final List<Specialist> masters;
  final List<WorkingDay> hours;
  final Map<String, List<TimeOff>> away;
}

/// Bookings as a calendar: day (by specialist), week and month, with filters and history.
class CalendarTab extends StatefulWidget {
  const CalendarTab({super.key, required this.api});
  final BeautyApi api;

  @override
  State<CalendarTab> createState() => _CalendarTabState();
}

class _CalendarTabState extends State<CalendarTab> {
  CalendarView _view = CalendarView.day;
  DateTime _day = DateUtils.dateOnly(CityTime.now());
  BookingFilter _filter = const BookingFilter();
  int _revision = 0;
  _Data? _data;

  Future<_Data> _load() async {
    final range = viewRange(_view, _day);
    final results = await Future.wait<Object>([
      widget.api.appointmentList(from: range.start, to: range.end),
      widget.api.specialists(),
      widget.api.schedule(),
    ]);
    final masters = [for (final m in results[1] as List<Specialist>) if (m.active) m];
    final away = await Future.wait([for (final m in masters) widget.api.timeOffs(m.id)]);
    return _data = _Data(results[0] as AppointmentList, masters, results[2] as List<WorkingDay>,
        {for (final (i, m) in masters.indexed) m.id: away[i]});
  }

  void _step(int by) => setState(() {
        _day = _view == CalendarView.month
            ? DateTime(_day.year, _day.month + by)
            : DateUtils.addDaysToDate(_day, by * (_view == CalendarView.week ? 7 : 1));
      });

  Future<void> _push(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
    if (mounted) setState(() => _revision++);
  }

  Future<void> _filters() async {
    final services = await widget.api.services().catchError((Object _) => <SalonService>[]);
    if (!mounted) return;
    final chosen = await showFilters(context, current: _filter, masters: _data?.masters ?? const [], services: services);
    if (chosen != null && mounted) setState(() => _filter = chosen);
  }

  Future<void> _block() async {
    final masters = _data?.masters ?? const <Specialist>[];
    if (masters.isEmpty) return;
    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => TimeOffSheet(api: widget.api, masters: masters, day: _day),
    );
    if ((added ?? false) && mounted) setState(() => _revision++);
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final range = viewRange(_view, _day);
    Widget action(String key, IconData icon, String tooltip, VoidCallback onTap) => IconButton(
          key: Key(key),
          tooltip: tooltip,
          onPressed: onTap,
          icon: Badge(isLabelVisible: key == 'calendar-filters' && !_filter.isEmpty, child: Icon(icon, color: Colors.white)),
        );
    return BeautyPage(
      title: s['navBookings'],
      actions: [
        action('calendar-history', Icons.search, s['history'], () => _push(HistoryScreen(api: widget.api))),
        action('calendar-filters', Icons.tune, s['filters'], _filters),
      ],
      pills: BeautySegments(
        labels: [s['day'], s['week'], s['month']],
        selected: _view.index,
        onSelected: (i) => setState(() => _view = CalendarView.values[i]),
      ),
      body: BeautyLoad<_Data>(
        key: ValueKey('${range.start}-${range.end}-$_revision'),
        load: _load,
        builder: (context, data, reload) => Stack(children: [
          Positioned.fill(child: _body(context, s, data, reload)),
          if (_view == CalendarView.day && data.masters.isNotEmpty)
            Positioned(
              right: ZSpace.md,
              bottom: ZSpace.md,
              child: FloatingActionButton.extended(
                key: const Key('block-time'),
                heroTag: null,
                onPressed: _block,
                icon: const Icon(Icons.block),
                label: Text(s['blockTime']),
              ),
            ),
        ]),
      ),
    );
  }

  Widget _body(BuildContext context, BeautyStrings s, _Data data, Future<void> Function() reload) {
    final t = Theme.of(context).textTheme;
    final visits = data.visits.items;
    final material = MaterialLocalizations.of(context);
    final selected = onDay(visits, _day, _filter);
    final range = viewRange(_view, _day);
    int count(DateTime d) => busyCount(visits, d, _filter);
    final chips = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, ZSpace.xs),
      child: Row(children: [
        for (final (id, name) in [(null, s['fAll']), for (final m in data.masters) (m.id, m.name.split(' ').first)])
          Padding(
            padding: const EdgeInsets.only(right: ZSpace.sm),
            child: ChoiceChip(
              key: Key('chip-${id ?? 'all'}'),
              label: Text(name),
              showCheckmark: false,
              selected: id == null ? _filter.masters.isEmpty : _filter.masters.contains(id),
              onSelected: (_) => setState(() => _filter = BookingFilter(
                  status: _filter.status, serviceId: _filter.serviceId, masters: id == null ? const {} : {id})),
            ),
          ),
      ]),
    );
    Widget stepper(String title, Widget? trailing) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm),
          child: Row(children: [
            IconButton(key: const Key('calendar-prev'), tooltip: s['previous'], onPressed: () => _step(-1), icon: const Icon(Icons.chevron_left)),
            Expanded(
              child: Text(title,
                  textAlign: trailing == null ? TextAlign.center : TextAlign.start,
                  style: t.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
            ),
            ?trailing,
            IconButton(key: const Key('calendar-next'), tooltip: s['next'], onPressed: () => _step(1), icon: const Icon(Icons.chevron_right)),
          ]),
        );
    final dayTitle = capitalized(material.formatMediumDate(_day));
    final note = data.visits.truncated
        ? Padding(padding: const EdgeInsets.symmetric(horizontal: ZSpace.md), child: BeautyNote(s['truncated'], warning: true))
        : null;
    final rows = [
      if (selected.isEmpty) SizedBox(height: 200, child: ZEmptyState(title: s['noBookings'])),
      for (final v in selected)
        Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, 10),
          child: BookingRow(api: widget.api, visit: v, reload: reload),
        ),
    ];

    switch (_view) {
      case CalendarView.day:
        final drawn = selected.where((v) => occupies(v) || _filter.status != null).toList();
        final shown = [
          for (final m in data.masters)
            if (_filter.masters.isEmpty || _filter.masters.contains(m.id)) m
        ];
        final known = {for (final m in data.masters) m.id};
        final loose = drawn.where((v) => !known.contains(v.specialistId)).toList();
        final start = _day, end = DateUtils.addDaysToDate(_day, 1);
        final columns = [
          if (loose.isNotEmpty) DayColumn(null, s['unassigned'], loose, const []),
          for (final m in shown)
            DayColumn(m.id, m.name.split(' ').first, drawn.where((v) => v.specialistId == m.id).toList(), [
              for (final off in data.away[m.id] ?? const <TimeOff>[])
                if (off.from.isBefore(end) && off.to.isAfter(start)) off,
            ]),
        ];
        final hours = data.hours.where((h) => h.weekday == _day.weekday).firstOrNull;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          chips,
          stepper(dayTitle, BeautyChip('${count(_day)} ${s['bookingsCount']}', statusColors(context, 'none'))),
          ?note,
          if (hours == null) Padding(padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: 4), child: Text(s['dayOff'])),
          Expanded(
            child: columns.isEmpty
                ? ListView(children: rows)
                : DayGrid(
                    day: _day,
                    columns: columns,
                    hours: hours,
                    now: CityTime.now(),
                    open: (v) => _push(BookingScreen(api: widget.api, id: v.id)),
                  ),
          ),
        ]);
      case CalendarView.week:
        return ListView(physics: const AlwaysScrollableScrollPhysics(), children: [
          chips,
          stepper('${material.formatShortMonthDay(range.start)} – ${material.formatShortMonthDay(range.end)}', null),
          WeekStrip(from: range.start, selected: _day, count: count, onSelect: (d) => setState(() => _day = d)),
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, 12, ZSpace.md, ZSpace.sm),
            child: Text(dayTitle, style: t.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
          ),
          ?note,
          ...rows,
        ]);
      case CalendarView.month:
        return ListView(physics: const AlwaysScrollableScrollPhysics(), children: [
          stepper(capitalized(material.formatMonthYear(_day)), null),
          // A new month keeps the selection inside it, so picking a neighbour day turns the page.
          MonthGrid(range: range, selected: _day, count: count, onSelect: (d) => setState(() => _day = d)),
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, 12, ZSpace.md, ZSpace.sm),
            child: Text('$dayTitle · ${count(_day)} ${s['bookingsCount']}', style: t.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
          ),
          ?note,
          ...rows,
        ]);
    }
  }
}
