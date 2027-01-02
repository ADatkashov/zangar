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
import 'order_screen.dart';
import 'strings.dart';
import 'team_v31.dart';

/// One specialist's busy calendar (BZ-V3-081): the Неделя/Месяц switch, a scrolling
/// strip of days and the selected day's bookings from the partner bookings list
/// (server source, filtered by `specialistId`). Cancelled and declined requests do not
/// occupy the specialist and are not shown. Working hours are edited and read on the
/// specialist's schedule screen. Month mode is not drawn by the frame and keeps its grid.
class EmployeeActivityScreen extends StatefulWidget {
  const EmployeeActivityScreen({super.key, required this.api, required this.specialist, this.initialMonth});
  final OrdersApi api;
  final Specialist specialist;

  /// Test seam: the day/month shown first; the app starts at today.
  final DateTime? initialMonth;

  @override
  State<EmployeeActivityScreen> createState() => _EmployeeActivityScreenState();
}

enum _ActivityMode { week, month }

class _EmployeeActivityScreenState extends State<EmployeeActivityScreen> with LiveReload<EmployeeActivityScreen> {
  Map<DateTime, List<Order>>? _byDay;
  Object? _error;
  bool _loading = true;
  _ActivityMode _mode = _ActivityMode.week;
  late DateTime _month;

  /// The day of the week view.
  late DateTime _day;

  /// The day picked in month mode; none after paging to another month.
  DateTime? _selectedDay;

  @override
  Set<String> get liveTopics => const {RealtimeTopics.order};

  @override
  Future<void> liveReload() => _load();

  @override
  void initState() {
    super.initState();
    final anchor = _dayOf(widget.initialMonth ?? CityTime.now());
    _day = anchor;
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
      if (!mounted) return;
      setState(() {
        _byDay = activityByDay(all.where(_occupies).toList(), widget.specialist.id);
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

  static bool _occupies(Order o) => o.status != OrderStatus.cancelled && o.status != OrderStatus.declined;

  static DateTime _dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

  List<Order> _dayOrders(DateTime day) => <Order>[...?_byDay?[_dayOf(day)]]..sort((a, b) => a.slot.compareTo(b.slot));

  void _shiftMonth(int delta) => setState(() {
    _month = DateTime(_month.year, _month.month + delta);
    _selectedDay = null;
  });

  @override
  Widget build(BuildContext context) {
    return TeamPage(
      title: Strings.of(context)['activityTitle'],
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
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        children: [
          TeamSegments(
            labels: [s['activityWeek'], s['activityMonthMode']],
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
          else
            _weekSection(context, s),
        ],
      ),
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

  void _selectDay(DateTime day) => setState(() {
    _day = day;
    _selectedDay = day;
  });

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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ActivityDayStrip(selectedDay: _day, onSelect: _selectDay),
        const SizedBox(height: 8),
        ActivityDay(orders: _dayOrders(_day), onOpen: _openOrder),
      ],
    );
  }

  Future<void> _openOrder(Order order) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OrderScreen(order: order, api: widget.api),
      ),
    );
    if (mounted) await _load();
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
