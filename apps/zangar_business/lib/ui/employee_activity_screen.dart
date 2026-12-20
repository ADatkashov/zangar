import 'biz_chrome.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'order_screen.dart';
import 'order_presentation.dart' show kindOf, statusLabel;
import 'strings.dart';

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
  List<Order>? _orders;
  List<WorkDay>? _schedule;
  Object? _error;
  bool _loading = true;
  _ActivityMode _mode = _ActivityMode.week;
  late DateTime _month;
  late DateTime _weekStart;
  DateTime? _selectedDay;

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
        _orders = [for (final order in all) if (order.specialistId == widget.specialist.id) order];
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

  Map<DateTime, List<Order>> get _byDay {
    final grouped = <DateTime, List<Order>>{};
    for (final order in _orders ?? const <Order>[]) {
      grouped.putIfAbsent(_dayOf(order.slot), () => []).add(order);
    }
    return grouped;
  }

  List<Order> _dayOrders(DateTime day) => <Order>[...?_byDay[_dayOf(day)]]..sort((a, b) => a.slot.compareTo(b.slot));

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
    final months = switch (lang) { 'kk' => monthsKk, 'en' => monthsEn, _ => monthsRu };
    return '${months[_month.month - 1]} ${_month.year}';
  }

  String _weekLabel(String lang) {
    final start = _weekStart;
    final end = start.add(const Duration(days: 6));
    final months = switch (lang) { 'kk' => monthsKk, 'en' => monthsEn, _ => monthsRu };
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

  static int _minutesOf(String hhmm) {
    final parts = hhmm.split(':');
    return int.parse(parts[0]) * 60 + int.parse(parts[1]);
  }

  static String _fmtMinutes(int minutes) {
    final h = (minutes ~/ 60).toString().padLeft(2, '0');
    final m = (minutes % 60).toString().padLeft(2, '0');
    return '$h:$m';
  }

  /// Merged busy intervals [start, end) in minutes-of-day for [day], clipped to
  /// [window]. Null duration when any occupying order lacks `slotMinutes`.
  ({List<(int, int)> busy, bool known}) _busyIntervals(DateTime day, int start, int end) {
    final intervals = <(int, int)>[];
    var known = true;
    for (final order in _dayOrders(day)) {
      if (order.status == OrderStatus.cancelled || order.status == OrderStatus.declined) continue;
      final duration = order.slotMinutes;
      if (duration == null || duration <= 0) {
        known = false;
        continue;
      }
      final orderStart = order.slot.hour * 60 + order.slot.minute;
      final from = orderStart < start ? start : orderStart;
      final to = orderStart + duration > end ? end : orderStart + duration;
      if (to > from) intervals.add((from, to));
    }
    intervals.sort((a, b) => a.$1.compareTo(b.$1));
    final merged = <(int, int)>[];
    for (final interval in intervals) {
      if (merged.isNotEmpty && interval.$1 <= merged.last.$2) {
        final last = merged.removeLast();
        merged.add((last.$1, interval.$2 > last.$2 ? interval.$2 : last.$2));
      } else {
        merged.add(interval);
      }
    }
    return (busy: merged, known: known);
  }

  String _durLong(String lang, int minutes) {
    final h = minutes ~/ 60;
    final m = minutes % 60;
    return switch (lang) {
      'kk' => h > 0 && m > 0 ? '$h сағ $m мин' : h > 0 ? '$h сағ' : '$m мин',
      'en' => h > 0 && m > 0 ? '$h h $m min' : h > 0 ? (h == 1 ? '1 hour' : '$h hours') : '$m min',
      _ => h > 0 && m > 0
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
      'kk' => h > 0 && m > 0 ? '$h сағ $m мин' : h > 0 ? '$h сағ' : '$m мин',
      'en' => h > 0 && m > 0 ? '$h h $m min' : h > 0 ? '$h h' : '$m min',
      _ => h > 0 && m > 0 ? '$h ч $m мин' : h > 0 ? '$h ч' : '$m мин',
    };
  }

  String _hourWord(int h) => h % 10 == 1 && h % 100 != 11 ? 'час' : h % 10 >= 2 && h % 10 <= 4 && (h % 100 < 10 || h % 100 >= 20) ? 'часа' : 'часов';

  String _ordersWord(Strings s, int n) {
    if (s.lang == 'kk') return s['activityOrder1'];
    if (s.lang == 'en') return n == 1 ? s['activityOrder1'] : s['activityOrder2'];
    return n % 10 == 1 && n % 100 != 11 ? s['activityOrder1'] : n % 10 >= 2 && n % 10 <= 4 && (n % 100 < 10 || n % 100 >= 20) ? s['activityOrder2'] : s['activityOrder5'];
  }

  String get _initials {
    final parts = widget.specialist.name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return parts.take(2).map((p) => String.fromCharCode(p.runes.first).toUpperCase()).join();
  }

  /// «Пн – Сб» + uniform hours when every working day shares them (ref 53 card);
  /// mixed hours degrade to the em dash instead of a fabricated range.
  (String, String) _scheduleText(Strings s) {
    final days = <WorkDay>[...?_schedule]..sort((a, b) => a.weekday.compareTo(b.weekday));
    if (days.isEmpty) return ('—', '—');
    final labels = [s['mon'], s['tue'], s['wed'], s['thu'], s['fri'], s['sat'], s['sun']];
    final contiguous = days.every((d) => d.weekday == days.first.weekday + days.indexOf(d));
    final range = contiguous
        ? (days.length == 1 ? labels[days.first.weekday - 1] : '${labels[days.first.weekday - 1]} – ${labels[days.last.weekday - 1]}')
        : [for (final d in days) labels[d.weekday - 1]].join(', ');
    final uniform = days.every((d) => d.start == days.first.start && d.end == days.first.end);
    return (range, uniform ? '${days.first.start} – ${days.first.end}' : '—');
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      appBar: BizAppBar(
        title: Text(s['employeeActivityTitle']),
        actions: [
          IconButton(
            key: const Key('refresh-activity'),
            tooltip: s['refresh'],
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _body(s),
    );
  }

  Widget _body(Strings s) {
    if (_loading && _orders == null) {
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
    if (error != null && _orders == null) {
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
          _identityCard(s),
          const SizedBox(height: ZSpace.md),
          _modeBar(s),
          const SizedBox(height: ZSpace.md),
          if (_mode == _ActivityMode.month) _monthSection(s) else if (_mode == _ActivityMode.week) _weekSection(s) else _listSection(s),
        ],
      ),
    );
  }

  Widget _identityCard(Strings s) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final (range, hours) = _scheduleText(s);
    final specialty = widget.specialist.specialtyFor(s.lang);
    final avatar = CircleAvatar(
      radius: 30,
      backgroundColor: dark ? const Color(0xFF2E2350) : const Color(0xFFEAE3FC),
      child: Text(_initials, style: theme.textTheme.titleLarge?.copyWith(color: const Color(0xFF7025EF), fontWeight: FontWeight.w800)),
    );
    final identity = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.specialist.name, key: const Key('activity-identity-name'), maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        if (specialty != null) Text(specialty, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall?.copyWith(color: colors.muted)),
        const SizedBox(height: ZSpace.xs),
        // Ref 53 identity pill: mint with a green dot while active.
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: widget.specialist.active ? const Color(0xFFD9FBE7) : colors.skeleton,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: widget.specialist.active ? const Color(0xFF16A34A) : colors.muted)),
              const SizedBox(width: 6),
              Text(
                widget.specialist.active ? s['employeeActive'] : s['inactive'],
                style: theme.textTheme.bodySmall?.copyWith(color: widget.specialist.active ? const Color(0xFF067647) : colors.muted, fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ],
    );
    final scheduleBox = Container(
      key: const Key('activity-schedule-card'),
      padding: const EdgeInsets.all(ZSpace.sm),
      decoration: BoxDecoration(color: dark ? const Color(0xFF2E2350) : const Color(0xFFF4F1FE), borderRadius: BorderRadius.circular(14)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.calendar_month_outlined, color: Color(0xFF7025EF), size: 22),
          const SizedBox(width: ZSpace.xs),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s['activityScheduleShort'], style: theme.textTheme.bodySmall?.copyWith(color: colors.muted)),
              Text(range, key: const Key('activity-schedule-range'), style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
              Text(hours, key: const Key('activity-schedule-hours'), style: theme.textTheme.bodySmall),
            ],
          ),
        ],
      ),
    );
    return ZCard(
      key: const Key('activity-identity'),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Narrow widths (320dp, 200% text): the schedule box stacks below the
          // identity row instead of squeezing the status badge (ref 53 keeps
          // the side-by-side card only where it fits).
          if (constraints.maxWidth < 340) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [avatar, const SizedBox(width: ZSpace.md), Expanded(child: identity)]),
                const SizedBox(height: ZSpace.sm),
                scheduleBox,
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [avatar, const SizedBox(width: ZSpace.md), Expanded(child: identity), const SizedBox(width: ZSpace.sm), scheduleBox],
          );
        },
      ),
    );
  }

  Widget _modeBar(Strings s) {
    final theme = Theme.of(context);
    Widget segment(_ActivityMode mode, String label) {
      final selected = _mode == mode;
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Material(
            color: selected ? const Color(0xFF7025EF) : Colors.transparent,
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
                  style: theme.textTheme.bodyMedium?.copyWith(color: selected ? Colors.white : theme.textTheme.bodyMedium?.color, fontWeight: selected ? FontWeight.w800 : FontWeight.w600),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF241A3F) : const Color(0xFFF1EEFB), borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(children: [
          segment(_ActivityMode.week, s['activityWeek']),
          segment(_ActivityMode.month, s['activityMonthMode']),
          segment(_ActivityMode.list, s['activityList']),
        ]),
      ),
    );
  }

  Widget _periodNav(Strings s, {required String labelKey, required String label, required String prevKey, required String nextKey, required VoidCallback onPrev, required VoidCallback onNext}) {
    final theme = Theme.of(context);
    Widget arrow(String k, IconData icon, String tooltip, VoidCallback onPressed) => DecoratedBox(
          decoration: BoxDecoration(color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF2E2350) : const Color(0xFFF1EEFB), borderRadius: BorderRadius.circular(999)),
          child: IconButton(key: Key(k), tooltip: tooltip, onPressed: onPressed, icon: Icon(icon), constraints: const BoxConstraints(minWidth: 48, minHeight: 40)),
        );
    return Row(
      children: [
        arrow(prevKey, Icons.chevron_left, s['back'], onPrev),
        Expanded(
          child: Text(label, key: Key(labelKey), textAlign: TextAlign.center, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        ),
        arrow(nextKey, Icons.chevron_right, s['nextPeriod'], onNext),
      ],
    );
  }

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
        _calendarGrid(s),
        const SizedBox(height: ZSpace.md),
        _selectedDaySection(s),
      ],
    );
  }

  Widget _weekSection(Strings s) {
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
        _weekStrip(s),
        const SizedBox(height: ZSpace.md),
        _timelineCard(s),
        const SizedBox(height: ZSpace.md),
        _summaryTiles(s),
      ],
    );
  }

  Widget _weekStrip(Strings s) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final labels = [s['mon'], s['tue'], s['wed'], s['thu'], s['fri'], s['sat'], s['sun']];
    return Row(
      children: [
        for (var i = 0; i < 7; i++)
          Builder(builder: (context) {
            final day = _weekStart.add(Duration(days: i));
            final selected = _selectedDay == day;
            final working = _windowFor(day) != null;
            final keyDate = '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Material(
                  color: selected ? const Color(0xFF7025EF) : !working ? (dark ? const Color(0xFF3A2430) : const Color(0xFFFDECEC)) : colors.card,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    key: Key('activity-week-day-$keyDate'),
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => setState(() => _selectedDay = day),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(
                        children: [
                          Text(labels[i], style: theme.textTheme.bodySmall?.copyWith(color: selected ? Colors.white : working ? colors.muted : const Color(0xFFD6455B))),
                          const SizedBox(height: 2),
                          Text(
                            '${day.day}',
                            style: theme.textTheme.titleMedium?.copyWith(color: selected ? Colors.white : working ? colors.ink : const Color(0xFFD6455B), fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(shape: BoxShape.circle, color: selected ? Colors.white : working ? const Color(0xFF22C55E) : const Color(0xFFF43F5E)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }

  String _dayTitle(String lang, DateTime day) {
    final weekdays = switch (lang) { 'kk' => weekdaysFullKk, 'en' => weekdaysFullEn, _ => weekdaysFullRu };
    final months = switch (lang) { 'kk' => monthsFullKk, 'en' => monthsFullEn, _ => monthsFullRu };
    return '${weekdays[day.weekday - 1]}, ${day.day} ${months[day.month - 1]}';
  }

  Widget _timelineCard(Strings s) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final day = _selectedDay ?? _weekStart;
    final orders = _dayOrders(day);
    final window = _windowFor(day);
    final occupying = [for (final o in orders) if (o.status != OrderStatus.cancelled && o.status != OrderStatus.declined) o];

    final segments = <Widget>[];
    if (window != null) {
      final start = _minutesOf(window.start);
      final end = _minutesOf(window.end);
      final (:busy, :known) = _busyIntervals(day, start, end);
      var cursor = start;
      final freeBefore = <(int, int)>[];
      for (final interval in busy) {
        if (interval.$1 > cursor) freeBefore.add((cursor, interval.$1));
        cursor = interval.$2 > cursor ? interval.$2 : cursor;
      }
      if (end > cursor) freeBefore.add((cursor, end));
      final gaps = [for (final g in freeBefore) if (g.$2 - g.$1 >= 15) g];
      // Merge busy + gaps back into chronological segment order.
      final items = <(int, int, Order?)>[
        for (final o in occupying) if (o.slotMinutes != null) (o.slot.hour * 60 + o.slot.minute, (o.slot.hour * 60 + o.slot.minute) + o.slotMinutes!, o),
        for (final g in gaps) (g.$1, g.$2, null),
      ]..sort((a, b) => a.$1.compareTo(b.$1));
      for (final item in items) {
        // Ref 53 timeline is time-proportional: ~36dp per hour at capture scale.
        final height = ((item.$2 - item.$1) / 60 * 36).clamp(38.0, 220.0);
        segments.add(_segmentRow(s, _fmtMinutes(item.$1), item.$3 == null ? _freeBlock(s, item.$1, item.$2 - item.$1, height) : _orderBlock(s, item.$3!, item.$1, item.$2, height)));
      }
      if (!known && occupying.isNotEmpty) {
        // Orders without a duration snapshot render as start-only blocks.
        for (final o in occupying) {
          if (o.slotMinutes == null) {
            segments.add(_segmentRow(s, _fmtMinutes(o.slot.hour * 60 + o.slot.minute), _orderBlock(s, o, o.slot.hour * 60 + o.slot.minute, null)));
          }
        }
      }
    } else {
      for (final o in occupying) {
        final from = o.slot.hour * 60 + o.slot.minute;
        segments.add(_segmentRow(s, _fmtMinutes(from), _orderBlock(s, o, from, o.slotMinutes == null ? null : from + o.slotMinutes!)));
      }
    }

    return ZCard(
      key: const Key('activity-timeline'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_dayTitle(s.lang, day), key: const Key('activity-timeline-title'), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: ZSpace.sm),
          if (segments.isEmpty)
            Text(s['employeeActivityEmptyDay'], key: const Key('activity-empty-day'), style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted))
          else
            for (final segment in segments) segment,
        ],
      ),
    );
  }

  Widget _segmentRow(Strings s, String gutter, Widget child) {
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

  Widget _orderBlock(Strings s, Order order, int from, int? to, [double? height]) {
    final theme = Theme.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final range = to == null ? _fmtMinutes(from) : '${_fmtMinutes(from)} – ${_fmtMinutes(to)}';
    final block = Material(
      color: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EEFB),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: Key('activity-order-${order.id}'),
        borderRadius: BorderRadius.circular(14),
        onTap: () async {
          await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => OrderScreen(order: order, api: widget.api)));
          if (mounted) await _load();
        },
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
                    Text(order.serviceTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                    Row(
                      children: [
                        const Icon(Icons.location_on_outlined, size: 14, color: Color(0xFF7025EF)),
                        const SizedBox(width: 2),
                        Flexible(child: Text(order.address, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall)),
                      ],
                    ),
                  ],
                ),
              ),
              Text(range, key: Key('activity-block-time-${order.id}'), style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(width: 2),
              const Icon(Icons.chevron_right, color: Color(0xFF7025EF)),
            ],
          ),
        ),
      ),
    );
    return height == null ? block : SizedBox(height: height, child: block);
  }

  Widget _freeBlock(Strings s, int start, int minutes, [double? height]) {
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

  Widget _summaryTiles(Strings s) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final day = _selectedDay ?? _weekStart;
    final orders = [for (final o in _dayOrders(day)) if (o.status != OrderStatus.cancelled && o.status != OrderStatus.declined) o];
    final window = _windowFor(day);
    int? freeMinutes;
    int? loadPct;
    if (window != null) {
      final start = _minutesOf(window.start);
      final end = _minutesOf(window.end);
      final (:busy, :known) = _busyIntervals(day, start, end);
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
            decoration: BoxDecoration(color: colors.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: colors.outline)),
            child: Row(
              children: [
                leading ?? icon,
                const SizedBox(width: ZSpace.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(value, key: Key('$key-value'), maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                      Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall?.copyWith(color: colors.muted)),
                    ],
                  ),
                ),
              ],
            ),
          ),
    );
    return Row(
      children: [
        tile('activity-summary-orders', const Icon(Icons.work_outline, color: Color(0xFF7025EF), size: 28), '${orders.length}', _ordersWord(s, orders.length)),
        const SizedBox(width: ZSpace.sm),
        tile('activity-summary-free', const Icon(Icons.schedule_outlined, color: Color(0xFF2E9E4F), size: 28), freeMinutes == null ? '—' : _durShort(s.lang, freeMinutes), s['activityFreeLabel']),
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
        children.add(Padding(
          padding: const EdgeInsets.only(bottom: ZSpace.sm),
          child: Text(s['employeeActivityEmptyDay'], style: theme.textTheme.bodySmall?.copyWith(color: colors.muted)),
        ));
      } else {
        for (final order in orders) {
          children.add(Padding(
            padding: const EdgeInsets.only(bottom: ZSpace.sm),
            child: _orderCard(s, order),
          ));
        }
      }
    }
    if (!any) {
      children.add(Text(s['employeeActivityEmptyDay'], key: const Key('activity-empty-day'), style: theme.textTheme.bodySmall?.copyWith(color: colors.muted)));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
  }

  Widget _orderCard(Strings s, Order order) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    return ZCard(
      key: Key('activity-order-${order.id}'),
      onTap: () async {
        await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => OrderScreen(order: order, api: widget.api)));
        if (mounted) await _load();
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: ZSpace.sm,
            runSpacing: ZSpace.xs,
            children: [
              if (order.orderNumber.isNotEmpty) Text('№ ${order.orderNumber}', style: theme.textTheme.bodySmall?.copyWith(color: colors.muted)),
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

  Widget _calendarGrid(Strings s) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final byDay = _byDay;
    final firstWeekday = DateTime(_month.year, _month.month).weekday; // 1=Mon..7=Sun
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    String p2(int n) => n.toString().padLeft(2, '0');
    return GridView.count(
      crossAxisCount: 7,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        for (var i = 1; i < firstWeekday; i++) const SizedBox.shrink(),
        for (var day = 1; day <= daysInMonth; day++)
          Builder(builder: (context) {
            final date = DateTime(_month.year, _month.month, day);
            final count = byDay[date]?.length ?? 0;
            final selected = _selectedDay == date;
            return InkWell(
              key: Key('activity-day-${_month.year}-${p2(_month.month)}-${p2(day)}'),
              onTap: () => setState(() => _selectedDay = date),
              child: Center(
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? colors.primary : Colors.transparent,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '$day',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: selected ? colors.onPrimary : colors.ink,
                          fontWeight: count > 0 ? FontWeight.w700 : FontWeight.w400,
                        ),
                      ),
                      if (count > 0)
                        Text(
                          '$count',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: selected ? colors.onPrimary : colors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          }),
      ],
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
