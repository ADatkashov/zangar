import '../orders/activity_intervals.dart';
import 'activity_calendar.dart';
import 'biz_colors.dart';
import 'employee_week_grid.dart';
import 'activity_menu.dart';
import 'biz_chrome.dart';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'order_screen.dart';
import 'order_presentation.dart' show kindOf, statusLabel;
import 'strings.dart';

import 'activity_day.dart';
import 'activity_identity_card.dart';

/// One specialist's busy calendar (ref 53): identity + effective schedule card,
/// Неделя/Месяц/Список modes. The week timeline is built from the partner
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

class _EmployeeActivityScreenState extends State<EmployeeActivityScreen> {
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
  void initState() {
    super.initState();
    final anchor = _dayOf(widget.initialMonth ?? DateTime.now());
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

  String _monthLabel(String lang) {
    final months = switch (lang) {
      'kk' => monthsKk,
      'en' => monthsEn,
      _ => monthsRu,
    };
    return '${months[_month.month - 1]} ${_month.year}';
  }

  String _weekLabel(String lang) {
    final start = _weekStart;
    final end = start.add(const Duration(days: 6));
    final months = switch (lang) {
      'kk' => monthsKk,
      'en' => monthsEn,
      _ => monthsRu,
    };
    if (start.month == end.month && start.year == end.year) {
      return '${start.day} – ${end.day} ${months[start.month - 1]} ${start.year}';
    }
    return '${formatDay(lang, start)} – ${formatDay(lang, end)}';
  }

  WorkDay? _windowFor(DateTime day) {
    for (final entry in _schedule ?? const <WorkDay>[]) {
      if (entry.weekday == day.weekday) return entry;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      appBar: BizAppBar(
        title: Text(s['employeeActivityTitle']),
        actions: [
          ActivityMenu(
            grid: _grid,
            onRefresh: _loading ? null : _load,
            onToggle: () => setState(() {
              _grid = !_grid;
              _mode = _ActivityMode.week;
            }),
          ),
        ],
      ),
      body: _body(s),
    );
  }

  Widget _body(Strings s) {
    if (_loading && _byDay == null) {
      return ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          for (var i = 0; i < 3; i++)
            const Padding(
              padding: EdgeInsets.only(bottom: ZSpace.md),
              child: ZSkeleton(height: 96),
            ),
        ],
      );
    }
    final error = _error;
    if (error != null && _byDay == null) {
      if (isOfflineError(error)) {
        return ZOfflineState(
          key: const Key('activity-offline'),
          title: s['offlineTitle'],
          message: s['offlineBody'],
          retryLabel: s['retry'],
          onRetry: _load,
        );
      }
      return ZErrorState(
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
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          ActivityIdentityCard(specialist: widget.specialist, schedule: _schedule),
          const SizedBox(height: ZSpace.sm),
          _modeBar(s),
          const SizedBox(height: ZSpace.sm),
          if (_mode == _ActivityMode.month)
            _monthSection(s)
          else if (_mode == _ActivityMode.week)
            _weekSection(s)
          else
            _listSection(s),
        ],
      ),
    );
  }

  Widget _modeBar(Strings s) {
    final theme = Theme.of(context);
    final track = theme.brightness == Brightness.dark ? BizColors.brandPanelDark : BizColors.brandTrack;
    Widget segment(_ActivityMode mode, String label) {
      final selected = _mode == mode;
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Material(
            color: selected ? BizColors.brand : track,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              key: Key('activity-mode-${mode.name}'),
              borderRadius: BorderRadius.circular(12),
              onTap: () => setState(() {
                _mode = mode;
                if (mode == _ActivityMode.month) {
                  _month = DateTime(_selectedDay?.year ?? _month.year, _selectedDay?.month ?? _month.month);
                }
              }),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(
                  label,
                  key: Key('activity-mode-${mode.name}-label'),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: selected ? Colors.white : theme.textTheme.bodyMedium?.color,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        segment(_ActivityMode.week, s['activityWeek']),
        segment(_ActivityMode.month, s['activityMonthMode']),
        segment(_ActivityMode.list, s['activityList']),
      ],
    );
  }

  Widget _periodNav(
    Strings s, {
    required String labelKey,
    required String label,
    required String prevKey,
    required String nextKey,
    required VoidCallback onPrev,
    required VoidCallback onNext,
  }) {
    final theme = Theme.of(context);
    Widget arrow(String k, IconData icon, String tooltip, VoidCallback onPressed) => DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark ? BizColors.brandSurfaceDark : BizColors.brandTrack,
        borderRadius: BorderRadius.circular(999),
      ),
      child: IconButton(
        key: Key(k),
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon),
        constraints: const BoxConstraints(minWidth: 48, minHeight: 40),
      ),
    );
    return Row(
      children: [
        arrow(prevKey, Icons.chevron_left, s['back'], onPrev),
        Expanded(
          child: Text(
            label,
            key: Key(labelKey),
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        arrow(nextKey, Icons.chevron_right, s['nextPeriod'], onNext),
      ],
    );
  }

  void _selectDay(DateTime day) => setState(() => _selectedDay = day);

  Widget _monthSection(Strings s) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _periodNav(
          s,
          labelKey: 'activity-month-label',
          label: _monthLabel(s.lang),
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
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).muted),
                ),
              ),
          ],
        ),
        const SizedBox(height: ZSpace.xs),
        ActivityMonthGrid(month: _month, selectedDay: _selectedDay, byDay: _byDay ?? const {}, onSelect: _selectDay),
        const SizedBox(height: ZSpace.md),
        _selectedDaySection(s),
      ],
    );
  }

  Widget _weekSection(Strings s) {
    final day = _selectedDay ?? _weekStart;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _periodNav(
          s,
          labelKey: 'activity-week-label',
          label: _weekLabel(s.lang),
          prevKey: 'activity-prev-week',
          nextKey: 'activity-next-week',
          onPrev: () => _shiftWeek(-1),
          onNext: () => _shiftWeek(1),
        ),
        const SizedBox(height: ZSpace.sm),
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
          const SizedBox(height: ZSpace.sm),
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

  Widget _listSection(Strings s) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    var any = false;
    final children = <Widget>[
      _periodNav(
        s,
        labelKey: 'activity-week-label',
        label: _weekLabel(s.lang),
        prevKey: 'activity-prev-week',
        nextKey: 'activity-next-week',
        onPrev: () => _shiftWeek(-1),
        onNext: () => _shiftWeek(1),
      ),
      const SizedBox(height: ZSpace.md),
    ];
    for (var i = 0; i < 7; i++) {
      final day = _weekStart.add(Duration(days: i));
      final orders = _dayOrders(day);
      if (orders.isNotEmpty) any = true;
      children.add(Text(_dayTitle(s.lang, day), style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)));
      children.add(const SizedBox(height: ZSpace.xs));
      if (orders.isEmpty) {
        children.add(
          Padding(
            padding: const EdgeInsets.only(bottom: ZSpace.sm),
            child: Text(s['employeeActivityEmptyDay'], style: theme.textTheme.bodySmall?.copyWith(color: colors.muted)),
          ),
        );
      } else {
        for (final order in orders) {
          children.add(
            Padding(
              padding: const EdgeInsets.only(bottom: ZSpace.sm),
              child: _orderCard(s, order),
            ),
          );
        }
      }
    }
    if (!any) {
      children.add(
        Text(
          s['employeeActivityEmptyDay'],
          key: const Key('activity-empty-day'),
          style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
        ),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
  }

  Widget _orderCard(Strings s, Order order) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    return ZCard(
      key: Key('activity-order-${order.id}'),
      onTap: () => _openOrder(order),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: ZSpace.sm,
            runSpacing: ZSpace.xs,
            children: [
              if (order.orderNumber.isNotEmpty)
                Text('№ ${order.orderNumber}', style: theme.textTheme.bodySmall?.copyWith(color: colors.muted)),
              Text(order.serviceTitle, style: theme.textTheme.titleMedium),
              ZStatusBadge(kind: kindOf(order.status), label: statusLabel(s, order.status)),
            ],
          ),
          const SizedBox(height: ZSpace.xs),
          Text(formatWhen(s.lang, order.slot), style: theme.textTheme.bodySmall?.copyWith(color: colors.muted)),
        ],
      ),
    );
  }

  Widget _selectedDaySection(Strings s) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final day = _selectedDay;
    if (day == null || day.month != _month.month || day.year != _month.year) return const SizedBox.shrink();
    final orders = _dayOrders(day);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(formatDay(s.lang, day), style: theme.textTheme.titleMedium),
        const SizedBox(height: ZSpace.sm),
        if (orders.isEmpty)
          Text(
            s['employeeActivityEmptyDay'],
            key: const Key('activity-empty-day'),
            style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted),
          )
        else
          for (final order in orders)
            Padding(
              padding: const EdgeInsets.only(bottom: ZSpace.sm),
              child: _orderCard(s, order),
            ),
      ],
    );
  }
}
