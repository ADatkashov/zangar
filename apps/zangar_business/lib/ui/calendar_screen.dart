import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import '../realtime/live_reload.dart';
import 'biz_chrome.dart';
import 'calendar_week.dart';
import 'notifications_screen.dart';
import 'order_navigation.dart';
import 'order_tile.dart';
import 'schedule_screen.dart';
import 'strings.dart';

/// Design V2 «Календарь»: the company's orders of a day, picked on a week strip, and the way to the working hours.
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key, required this.api});
  final OrdersApi api;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> with LiveReload<CalendarScreen> {
  List<Order>? _orders;
  Object? _error;
  DateTime _day = DateUtils.dateOnly(CityTime.now());

  @override
  Set<String> get liveTopics => const {RealtimeTopics.order, RealtimeTopics.membership};

  @override
  Future<void> liveReload() => _load();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final orders = await widget.api.list();
      if (mounted) {
        setState(() {
          _orders = orders;
          _error = null;
        });
      }
    } catch (e) {
      // A failed reload keeps what is on screen.
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _open(Order order) async {
    await openBusinessOrder(
      context,
      api: widget.api,
      order: order,
      notificationsBuilder: (_) => NotificationsScreen(api: widget.api),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BizHeader(title: s['calendar']),
          Expanded(child: _body(s)),
        ],
      ),
    );
  }

  Widget _body(Strings s) {
    final orders = _orders;
    if (orders == null) {
      final e = _error;
      if (e == null) return const Center(child: CircularProgressIndicator());
      return isOfflineError(e)
          ? ZOfflineState(
              key: const Key('calendar-offline'),
              title: s['offlineTitle'],
              message: s['offlineBody'],
              retryLabel: s['retry'],
              onRetry: _load,
            )
          : ZErrorState(
              key: const Key('calendar-error'),
              title: s['loadFailedTitle'],
              message: s['loadFailedBody'],
              retryLabel: s['retry'],
              onRetry: _load,
            );
    }
    final shown = [
      for (final o in orders)
        if (o.status != OrderStatus.cancelled && o.status != OrderStatus.declined) o,
    ]..sort((a, b) => a.slot.compareTo(b.slot));
    final ofDay = [
      for (final o in shown)
        if (DateUtils.isSameDay(o.slot, _day)) o,
    ];
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.xs, ZSpace.md, ZSpace.lg),
        children: [
          CalendarWeek(
            day: _day,
            count: (date) => shown.where((o) => DateUtils.isSameDay(o.slot, date)).length,
            onDay: (date) => setState(() => _day = date),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: ZSpace.md),
            child: Text(
              s['v2OnDay'].replaceAll('{date}', MaterialLocalizations.of(context).formatShortMonthDay(_day)),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          if (ofDay.isEmpty) ZEmptyState(key: const Key('calendar-empty'), title: s['v2NoOrdersDay']),
          for (final order in ofDay)
            OrderTile(key: Key('calendar-order-${order.id}'), order: order, onTap: () => _open(order)),
          const SizedBox(height: ZSpace.sm),
          FilledButton.tonalIcon(
            key: const Key('calendar-hours'),
            icon: const Icon(Icons.schedule),
            label: Text(s['v2WorkingHours']),
            onPressed: () =>
                Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ScheduleScreen(api: widget.api))),
          ),
        ],
      ),
    );
  }
}
