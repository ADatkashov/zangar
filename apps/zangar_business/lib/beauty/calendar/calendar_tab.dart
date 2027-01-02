import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../beauty_kit.dart';
import '../beauty_strings.dart';
import '../booking_row.dart';
import '../booking_screen.dart';
import '../time_off_sheet.dart';
import '../walk_in_screen.dart';
import 'agenda.dart';
import 'calendar_model.dart';
import 'counts.dart';
import 'day_grid.dart';
import 'free_window_sheet.dart';
import 'free_windows.dart';
import 'period_views.dart';

class _Data {
  const _Data(this.visits, this.masters, this.hours, this.away, this.own);
  final AppointmentList visits;
  final List<Specialist> masters;
  final List<WorkingDay> hours;
  final Map<String, List<TimeOff>> away;

  /// Own hours and breaks; a specialist whose schedule did not load has no free windows.
  final Map<String, SpecialistSchedule> own;
}

/// The calendar: a day by specialist, the week in numbers, or the month.
class CalendarTab extends StatefulWidget {
  const CalendarTab({super.key, required this.api, this.actions = const []});
  final BeautyApi api;
  final List<Widget> actions;

  @override
  State<CalendarTab> createState() => _CalendarTabState();
}

class _CalendarTabState extends State<CalendarTab> {
  CalendarView _view = CalendarView.day;
  DateTime _day = DateUtils.dateOnly(CityTime.now());
  String? _master;
  int _revision = 0;
  _Data? _data;

  Future<SpecialistSchedule?> _schedule(String id) async {
    try {
      return await widget.api.specialistSchedule(id);
    } on BeautyException {
      return null;
    }
  }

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
    final own = await Future.wait([for (final m in masters) _schedule(m.id)]);
    return _data = _Data(visits, masters, hours, {for (final (i, m) in masters.indexed) m.id: away[i]},
        {for (final (i, m) in masters.indexed) m.id: ?own[i]});
  }

  /// The previous or next week or month.
  void _step(int by) => setState(() {
        _day = _view == CalendarView.month ? DateTime(_day.year, _day.month + by) : DateUtils.addDaysToDate(_day, by * 7);
      });

  Future<void> _pickDate() async {
    final today = DateUtils.dateOnly(CityTime.now());
    final first = DateUtils.addDaysToDate(today, -365), last = DateUtils.addDaysToDate(today, 365);
    final picked = await showDatePicker(
        context: context,
        initialDate: _day.isBefore(first) ? first : (_day.isAfter(last) ? last : _day),
        firstDate: first,
        lastDate: last);
    if (picked != null && mounted) setState(() => _day = picked);
  }

  void _showDay(DateTime date) => setState(() {
        _day = date;
        _view = CalendarView.day;
      });

  void _refresh() {
    if (mounted) setState(() => _revision++);
  }

  Future<void> _open(String id) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookingScreen(api: widget.api, id: id)));
    _refresh();
  }

  Future<void> _block({String? master, Span? span}) async {
    final masters = _data?.masters ?? const <Specialist>[];
    if (masters.isEmpty) return;
    final added = await showSalonSheet<bool>(
      context,
      builder: (_) => TimeOffSheet(
          api: widget.api, specialistId: master ?? _master, masters: masters, day: _day, from: span?.from, to: span?.to),
    );
    if (added ?? false) _refresh();
  }

  Future<void> _addVisit({String? master}) async {
    final added = await Navigator.of(context)
        .push(MaterialPageRoute<bool>(builder: (_) => WalkInScreen(api: widget.api, day: _day, specialistId: master)));
    if (added ?? false) _refresh();
  }

  Future<void> _openFree(Specialist master, Span span) async {
    final names = [for (final m in _data?.masters ?? const <Specialist>[]) m.name];
    final chosen = await showFreeWindow(context, master: shortName(master.name, names), span: span);
    if (!mounted || chosen == null) return;
    await (chosen == FreeChoice.visit ? _addVisit(master: master.id) : _block(master: master.id, span: span));
  }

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
        // Built whole (one day or month), so every block exists for accessibility.
        builder: (context, data, reload) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: _body(context, s, data, reload)),
        ),
      ),
    );
  }

  /// The week or month heading: it opens the date picker, and a swipe over the period below it steps one on.
  Widget _period(BuildContext context, BeautyStrings s, String title, TextStyle style) => Semantics(
        button: true,
        tooltip: s['pickDate'],
        child: InkWell(
          key: const Key('calendar-period'),
          onTap: _pickDate,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(title, style: style.copyWith(color: ZV31.of(context).ink)),
          ),
        ),
      );

  Widget _swipe(Widget child) => GestureDetector(
        key: const Key('calendar-swipe'),
        behavior: HitTestBehavior.translucent,
        onHorizontalDragEnd: (d) {
          final v = d.primaryVelocity ?? 0;
          if (v != 0) _step(v < 0 ? 1 : -1);
        },
        child: child,
      );

  List<Widget> _body(BuildContext context, BeautyStrings s, _Data data, Future<void> Function() reload) {
    final visits = data.visits.items;
    final filter = BookingFilter(masters: {?_master});
    int count(DateTime d) => busyCount(visits, d, filter);
    final from = weekStart(_day);
    return [
      SalonChips(
        keys: [for (final v in CalendarView.values) Key('view-${v.name}')],
        labels: [s['day'], s['week'], s['month']],
        selected: {_view.index},
        onSelected: (i) => setState(() => _view = CalendarView.values[i]),
      ),
      if (data.visits.truncated) BizNote(s['truncated'], warning: true),
      if (_master != null)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            key: const Key('all-masters'),
            onPressed: () => setState(() => _master = null),
            child: Text('${s['showAllMasters']} ×'),
          ),
        ),
      ...switch (_view) {
        CalendarView.day => [
            DayScroller(key: const ValueKey('days'), selected: _day, onSelect: (d) => setState(() => _day = d)),
            ..._dayBody(context, s, data, filter, reload),
          ],
        CalendarView.week => _weekBody(context, s, data, from, count, filter),
        CalendarView.month => _monthBody(context, s, data, count, filter, reload),
      },
    ];
  }

  /// BZ-V3-146: the week's bars and the nearest three days of it.
  List<Widget> _weekBody(BuildContext context, BeautyStrings s, _Data data, DateTime from, int Function(DateTime) count,
      BookingFilter filter) {
    final days = [for (var i = 0; i < 7; i++) DateUtils.addDaysToDate(from, i)];
    final today = days.indexWhere((d) => DateUtils.isSameDay(d, CityTime.now()));
    return [
      _period(context, s, '${s['weekBookings']}: ${days.fold(0, (n, d) => n + count(d))}', ZV31Text.subtitle),
      _swipe(WeekBars(from: from, count: count, onSelect: _showDay)),
      SalonDivided([
        for (final date in days.skip(today.clamp(0, 4)).take(3)) _weekRow(context, s, data, date, filter),
      ]),
    ];
  }

  /// BZ-V3-176: the month and the next two bookings of the chosen day.
  List<Widget> _monthBody(BuildContext context, BeautyStrings s, _Data data, int Function(DateTime) count,
      BookingFilter filter, Future<void> Function() reload) {
    final lang = Localizations.localeOf(context).languageCode;
    final title = MaterialLocalizations.of(context).formatMonthYear(_day).replaceFirst(RegExp(r'\s*г\.$'), '');
    final found = onDay(data.visits.items, _day, filter).where(occupies).toList();
    final next = found.where((v) => v.end.isAfter(CityTime.now())).take(2).toList();
    final cut = found.length > 2 && next.isNotEmpty;
    return [
      _period(context, s, capitalized(title), ZV31Text.section),
      _swipe(MonthGrid(
        range: viewRange(_view, _day),
        selected: _day,
        count: count,
        onSelect: (d) => DateUtils.isSameDay(d, _day) ? _showDay(d) : setState(() => _day = d),
      )),
      InkWell(
        key: const Key('month-day'),
        onTap: () => _showDay(_day),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            '${zDayMonth(_day, lang)} · ${bookingCount(s.lang, found.length)}'
            '${cut ? ', ${s[next.length == 1 ? 'nearestOne' : 'nearest']} ${next.length}' : ''}',
            style: ZV31Text.subtitle.copyWith(color: ZV31.of(context).ink),
          ),
        ),
      ),
      SalonDivided([for (final v in cut ? next : found) BookingRow(api: widget.api, visit: v, reload: reload)]),
    ];
  }

  Widget _weekRow(BuildContext context, BeautyStrings s, _Data data, DateTime date, BookingFilter filter) {
    final found = onDay(data.visits.items, date, filter).where(occupies).toList();
    final waiting = found.where((v) => v.status == 'pending').length;
    final names = s['weekdays'].split(' ');
    return ZV31ListRow(
      key: Key('week-row-${date.weekday}'),
      icon: ZV31Glyph.calendar,
      title: '${names[date.weekday - 1]}, ${date.day}',
      subtitle: found.isEmpty
          ? s['noRecords']
          : [bookingCount(s.lang, found.length), if (waiting > 0) '$waiting ${s[waiting % 10 == 1 && waiting % 100 != 11 ? 'waitsOne' : 'waitsShort']}'].join(' · '),
      onTap: () => _showDay(date),
    );
  }

  List<Widget> _dayBody(
      BuildContext context, BeautyStrings s, _Data data, BookingFilter filter, Future<void> Function() reload) {
    final visits = data.visits.items;
    final drawn = onDay(visits, _day, filter).where(occupies).toList();
    final shown = [for (final m in data.masters) if (_master == null || m.id == _master) m];
    final end = DateUtils.addDaysToDate(_day, 1);
    List<TimeOff> awayOf(String id) =>
        [for (final off in data.away[id] ?? const <TimeOff>[]) if (off.from.isBefore(end) && off.to.isAfter(_day)) off];
    final known = {for (final m in data.masters) m.id};
    final loose = drawn.where((v) => !known.contains(v.specialistId)).toList();
    final names = [for (final m in data.masters) m.name];
    final columns = [
      if (loose.isNotEmpty) DayColumn(null, s['unassigned'], loose, const []),
      for (final m in shown)
        DayColumn(m.id, shortName(m.name, names), drawn.where((v) => v.specialistId == m.id).toList(), awayOf(m.id)),
    ];
    final free = [
      for (final m in shown)
        if (data.own[m.id] case final own? when m.available && !m.restricted)
          for (final span in freeWindows(
              day: _day,
              now: CityTime.now(),
              salonHours: data.hours,
              own: own,
              visits: [for (final v in drawn) if (v.specialistId == m.id) v],
              away: awayOf(m.id)))
            (m, span),
    ];
    final z = ZV31.of(context);
    return [
      if (data.hours.every((h) => h.weekday != _day.weekday))
        Text(s['dayOff'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
      if (columns.isNotEmpty)
        DayGrid(
          day: _day,
          columns: columns,
          hours: data.hours.where((h) => h.weekday == _day.weekday).firstOrNull,
          open: (v) => _open(v.id),
          onName: data.masters.length > 1 ? (id) => setState(() => _master = id) : null,
        ),
      const Divider(),
      SalonSection('${s['allMasters']} · ${bookingCount(s.lang, drawn.length)}'),
      Agenda(
        api: widget.api,
        visits: drawn,
        away: [for (final m in shown) for (final off in awayOf(m.id)) (m.name, off)],
        free: free,
        reload: reload,
        openFree: _openFree,
        names: names,
      ),
      // The frame adds and blocks from a free window. A day that has none (full, off, late or not loaded) keeps
      // both actions reachable here.
      if (free.isEmpty && !_day.isBefore(DateUtils.dateOnly(CityTime.now()))) ...[
        ZV31Button(key: const Key('add-visit'), label: s['addVisit'], icon: ZV31Glyph.plus, onPressed: _addVisit),
        if (data.masters.isNotEmpty)
          ZV31Button(
              key: const Key('block-time'),
              label: s['blockTime'],
              icon: ZV31Glyph.lock,
              style: ZV31ButtonStyle.secondary,
              onPressed: _block),
      ],
    ];
  }
}
