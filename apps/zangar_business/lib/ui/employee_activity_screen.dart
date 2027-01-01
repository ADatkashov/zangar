import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'biz_states.dart';
import '../orders/activity_intervals.dart';
import '../orders/models.dart';
import '../orders/orders_api.dart';
import '../realtime/live_reload.dart';
import 'activity_calendar.dart';
import 'activity_day.dart';
import 'activity_labels.dart';
import 'activity_menu.dart';
import 'employee_week_grid.dart';
import 'order_screen.dart';
import 'specialist_presentation.dart';
import 'strings.dart';
import 'team_v31.dart';

/// One specialist's busy calendar (BZ-V3-081): Неделя/Месяц/Список modes and the effective
/// schedule. The week view is built from the partner
/// bookings list (server source, filtered by `specialistId`) and the duration
/// snapshot on each order (`slotMinutes`, Flyway V35) inside the effective
/// working window: the specialist's personal schedule when set, else the
/// partner schedule. Without a window or a duration the free/load values are
/// shown as `—`, never invented. No break/lunch field exists server-side, so
/// no break block is fabricated. Month mode keeps the original grid and keys.
class EmployeeActivityScreen extends StatefulWidget {
  const EmployeeActivityScreen({super.key, required this.api, required this.specialist, this.initialMonth});
  final OrdersApi api;
  final Specialist specialist;

  /// Test seam: the day/month shown first; the app starts at today.
  final DateTime? initialMonth;

  @override
  State<EmployeeActivityScreen> createState() => _EmployeeActivityScreenState();
}

enum _ActivityMode { week, month, list }

class _EmployeeActivityScreenState extends State<EmployeeActivityScreen> with LiveReload<EmployeeActivityScreen> {
  Map<DateTime, List<Order>>? _byDay;
  List<WorkDay>? _schedule;
  Object? _error;
  bool _loading = true;
  _ActivityMode _mode = _ActivityMode.week;
  late DateTime _month;
  late DateTime _weekStart;
  DateTime? _selectedDay;

  /// Week mode shows the ref-53 day by default; the menu switches to the ref-65 grid.
  bool _grid = false;

  @override
  Set<String> get liveTopics => const {RealtimeTopics.order, RealtimeTopics.availability};

  @override
  Future<void> liveReload() => _load();

  @override
  void initState() {
    super.initState();
    final anchor = _dayOf(widget.initialMonth ?? CityTime.now());
    _weekStart = anchor.subtract(Duration(days: anchor.weekday - 1));
    _selectedDay = anchor;
    _month = DateTime(anchor.year, anchor.month);
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final all = await widget.api.list();
      List<WorkDay>? schedule;
      try {
        final own = await widget.api.specialistSchedule(widget.specialist.id);
        schedule = own.isNotEmpty ? own : await widget.api.schedule();
      } catch (_) {
        schedule = null; // honest `—` tiles; orders still render
      }
      if (!mounted) return;
      setState(() {
        _byDay = activityByDay(all, widget.specialist.id);
        _schedule = schedule;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  static DateTime _dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

  List<Order> _dayOrders(DateTime day) => <Order>[...?_byDay?[_dayOf(day)]]..sort((a, b) => a.slot.compareTo(b.slot));

  void _shiftMonth(int delta) => setState(() {
    _month = DateTime(_month.year, _month.month + delta);
    _selectedDay = null;
  });

  void _shiftWeek(int delta) => setState(() {
    _weekStart = _weekStart.add(Duration(days: 7 * delta));
    final selected = _selectedDay;
    if (selected != null) _selectedDay = selected.add(Duration(days: 7 * delta));
  });

  WorkDay? _windowFor(DateTime day) {
    for (final entry in _schedule ?? const <WorkDay>[]) {
      if (entry.weekday == day.weekday) return entry;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return TeamPage(
      title: Strings.of(context)['activityTitle'],
      trailing: ActivityMenu(
        grid: _grid,
        onRefresh: _loading ? null : _load,
        onToggle: () => setState(() {
          _grid = !_grid;
          _mode = _ActivityMode.week;
        }),
      ),
      builder: (context) => _body(context, Strings.of(context)),
    );
  }

  Widget _body(BuildContext context, Strings s) {
    if (_loading && _byDay == null) {
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          for (var i = 0; i < 3; i++) const Padding(padding: EdgeInsets.only(bottom: 12), child: ZSkeleton(height: 72)),
        ],
      );
    }
    final error = _error;
    if (error != null && _byDay == null) {
      if (isOfflineError(error)) {
        return BizOfflineState(
          key: const Key('activity-offline'),
          title: s['offlineTitle'],
          message: s['offlineStateBody'],
          retryLabel: s['retry'],
          onRetry: _load,
        );
      }
      return BizErrorState(
        key: const Key('activity-error'),
        title: s['loadFailedTitle'],
        message: s['loadFailedBody'],
        retryLabel: s['retry'],
        onRetry: _load,
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        children: [
          TeamSegments(
            labels: [s['activityWeek'], s['activityMonthMode'], s['activityList']],
            keys: [for (final mode in _ActivityMode.values) Key('activity-mode-${mode.name}')],
            labelKeys: [for (final mode in _ActivityMode.values) Key('activity-mode-${mode.name}-label')],
            selected: _mode.index,
            onSelected: (i) => setState(() {
              _mode = _ActivityMode.values[i];
              if (_mode == _ActivityMode.month) {
                _month = DateTime(_selectedDay?.year ?? _month.year, _selectedDay?.month ?? _month.month);
              }
            }),
          ),
          const SizedBox(height: 12),
          if (_mode == _ActivityMode.month)
            _monthSection(context, s)
          else if (_mode == _ActivityMode.week)
            _weekSection(context, s)
          else
            _listSection(context, s),
          const SizedBox(height: 16),
          _workHours(context, s),
        ],
      ),
    );
  }

  /// The effective working window the free time and load are computed against.
  Widget _workHours(BuildContext context, Strings s) {
    final (range, uniform) = specialistScheduleParts(s, _schedule);
    return DefaultTextStyle.merge(
      key: const Key('activity-schedule-card'),
      style: ZV31Text.caption.copyWith(color: ZV31.of(context).inkMuted),
      child: TeamFacts([
        Text(widget.specialist.name, key: const Key('activity-identity-name')),
        Text(s['activityScheduleShort']),
        Text(range, key: const Key('activity-schedule-range')),
        Text(uniform ?? '—', key: const Key('activity-schedule-hours')),
      ]),
    );
  }

  Widget _periodNav(
    BuildContext context,
    Strings s, {
    required String labelKey,
    required String label,
    required String prevKey,
    required String nextKey,
    required VoidCallback onPrev,
    required VoidCallback onNext,
  }) {
    Widget arrow(String k, IconData icon, String tooltip, VoidCallback onPressed) =>
        IconButton(key: Key(k), tooltip: tooltip, onPressed: onPressed, icon: Icon(icon));
    return Row(
      children: [
        arrow(prevKey, Icons.chevron_left, s['back'], onPrev),
        Expanded(
          child: Text(label, key: Key(labelKey), textAlign: TextAlign.center, style: ZV31Text.label.copyWith(color: ZV31.of(context).ink)),
        ),
        arrow(nextKey, Icons.chevron_right, s['nextPeriod'], onNext),
      ],
    );
  }

  Widget _weekNav(BuildContext context, Strings s) => _periodNav(
    context,
    s,
    labelKey: 'activity-week-label',
    label: weekLabel(s.lang, _weekStart),
    prevKey: 'activity-prev-week',
    nextKey: 'activity-next-week',
    onPrev: () => _shiftWeek(-1),
    onNext: () => _shiftWeek(1),
  );

  void _selectDay(DateTime day) => setState(() => _selectedDay = day);

  Widget _monthSection(BuildContext context, Strings s) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _periodNav(
          context,
          s,
          labelKey: 'activity-month-label',
          label: monthLabel(s.lang, _month),
          prevKey: 'activity-prev-month',
          nextKey: 'activity-next-month',
          onPrev: () => _shiftMonth(-1),
          onNext: () => _shiftMonth(1),
        ),
        const SizedBox(height: ZSpace.sm),
        Row(
          children: [
            for (final day in [s['mon'], s['tue'], s['wed'], s['thu'], s['fri'], s['sat'], s['sun']])
              Expanded(
                child: Text(
                  day,
                  textAlign: TextAlign.center,
                  style: ZV31Text.micro.copyWith(color: ZV31.of(context).inkMuted),
                ),
              ),
          ],
        ),
        const SizedBox(height: ZSpace.xs),
        ActivityMonthGrid(month: _month, selectedDay: _selectedDay, byDay: _byDay ?? const {}, onSelect: _selectDay),
        const SizedBox(height: ZSpace.md),
        _selectedDaySection(context, s),
      ],
    );
  }

  Widget _weekSection(BuildContext context, Strings s) {
    final day = _selectedDay ?? _weekStart;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _weekNav(context, s),
        const SizedBox(height: 4),
        if (_grid)
          ActivityWeekGrid(
            weekStart: _weekStart,
            selectedDay: _selectedDay,
            ordersOf: _dayOrders,
            isWorking: (d) => _windowFor(d) != null,
            onSelect: (d) => setState(() {
              _selectedDay = d;
              _grid = false;
            }),
            onOpen: _openOrder,
          )
        else ...[
          ActivityWeekStrip(weekStart: _weekStart, selectedDay: _selectedDay, isWorking: (d) => _windowFor(d) != null, onSelect: _selectDay),
          const SizedBox(height: 16),
          ActivityDay(title: _dayTitle(s.lang, day), orders: _dayOrders(day), window: _windowFor(day), onOpen: _openOrder),
        ],
      ],
    );
  }

  String _dayTitle(String lang, DateTime day) {
    final weekdays = switch (lang) {
      'kk' => weekdaysFullKk,
      'en' => weekdaysFullEn,
      _ => weekdaysFullRu,
    };
    final months = switch (lang) {
      'kk' => monthsFullKk,
      'en' => monthsFullEn,
      _ => monthsFullRu,
    };
    return '${weekdays[day.weekday - 1]}, ${day.day} ${months[day.month - 1]}';
  }

  Future<void> _openOrder(Order order) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OrderScreen(order: order, api: widget.api),
      ),
    );
    if (mounted) await _load();
  }

  Widget _listSection(BuildContext context, Strings s) {
    final z = ZV31.of(context);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    var any = false;
    final children = <Widget>[_weekNav(context, s), const SizedBox(height: 8)];
    for (var i = 0; i < 7; i++) {
      final day = DateUtils.addDaysToDate(_weekStart, i);
      final orders = _dayOrders(day);
      if (orders.isNotEmpty) any = true;
      children.add(Text(_dayTitle(s.lang, day), style: ZV31Text.subtitle.copyWith(color: z.ink)));
      if (orders.isEmpty) {
        children.add(Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(s['employeeActivityEmptyDay'], style: muted)));
      } else {
        children.addAll([for (final order in orders) ActivityOrderRow(order: order, onTap: () => _openOrder(order))]);
      }
      children.add(const SizedBox(height: 8));
    }
    if (!any) children.add(Text(s['employeeActivityEmptyDay'], key: const Key('activity-empty-day'), style: muted));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
  }

  Widget _selectedDaySection(BuildContext context, Strings s) {
    final z = ZV31.of(context);
    final day = _selectedDay;
    if (day == null || day.month != _month.month || day.year != _month.year) return const SizedBox.shrink();
    final orders = _dayOrders(day);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(formatDay(s.lang, day), style: ZV31Text.subtitle.copyWith(color: z.ink)),
        if (orders.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              s['employeeActivityEmptyDay'],
              key: const Key('activity-empty-day'),
              style: ZV31Text.caption.copyWith(color: z.inkMuted),
            ),
          )
        else
          for (final order in orders) ActivityOrderRow(order: order, onTap: () => _openOrder(order)),
      ],
    );
  }
}
