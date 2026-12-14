import 'biz_chrome.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'order_screen.dart';
import 'queue_screen.dart' show kindOf, statusLabel;
import 'strings.dart';

/// One specialist's month calendar built from the partner bookings list (the same
/// server source as the employee orders screen): days with orders carry a count,
/// tapping a day lists that day's orders. No separate activity endpoint exists,
/// and none is invented here.
class EmployeeActivityScreen extends StatefulWidget {
  const EmployeeActivityScreen({super.key, required this.api, required this.specialist, this.initialMonth});
  final OrdersApi api;
  final Specialist specialist;

  /// Test seam: the month shown first; the app starts at the current month.
  final DateTime? initialMonth;

  @override
  State<EmployeeActivityScreen> createState() => _EmployeeActivityScreenState();
}

class _EmployeeActivityScreenState extends State<EmployeeActivityScreen> {
  List<Order>? _orders;
  Object? _error;
  bool _loading = true;
  late DateTime _month;
  DateTime? _selectedDay;

  @override
  void initState() {
    super.initState();
    final now = widget.initialMonth ?? DateTime.now();
    _month = DateTime(now.year, now.month);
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
        _orders = [for (final order in all) if (order.specialistId == widget.specialist.id) order];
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

  void _shiftMonth(int delta) => setState(() {
        _month = DateTime(_month.year, _month.month + delta);
        _selectedDay = null;
      });

  String _monthLabel(String lang) {
    final months = switch (lang) { 'kk' => monthsKk, 'en' => monthsEn, _ => monthsRu };
    return '${months[_month.month - 1]} ${_month.year}';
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
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          Row(
            children: [
              IconButton(
                key: const Key('activity-prev-month'),
                tooltip: s['back'],
                onPressed: () => _shiftMonth(-1),
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Text(_monthLabel(s.lang), key: const Key('activity-month-label'), textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
              ),
              IconButton(
                key: const Key('activity-next-month'),
                tooltip: s['retry'],
                onPressed: () => _shiftMonth(1),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          const SizedBox(height: ZSpace.sm),
          Row(
            children: [
              for (final day in [s['mon'], s['tue'], s['wed'], s['thu'], s['fri'], s['sat'], s['sun']])
                Expanded(
                  child: Text(
                    day,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
                  ),
                ),
            ],
          ),
          const SizedBox(height: ZSpace.xs),
          _calendarGrid(s),
          const SizedBox(height: ZSpace.md),
          _selectedDaySection(s),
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
    if (day == null) return const SizedBox.shrink();
    final orders = <Order>[...?_byDay[day]]..sort((a, b) => a.slot.compareTo(b.slot));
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
              child: ZCard(
                key: Key('activity-order-${order.id}'),
                onTap: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => OrderScreen(order: order, api: widget.api)),
                  );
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
              ),
            ),
      ],
    );
  }
}
