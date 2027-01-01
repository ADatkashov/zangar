import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_workspaces/zangar_workspaces.dart';

import 'biz_states.dart';
import '../access/partner_access.dart';
import '../orders/models.dart';
import '../orders/orders_api.dart';
import '../realtime/live_reload.dart';
import 'calendar_controls.dart';
import 'calendar_format.dart';
import 'calendar_month.dart';
import 'calendar_order_row.dart';
import 'calendar_order_sheet.dart';
import 'calendar_timeline.dart';
import 'calendar_week.dart';
import 'notifications_screen.dart';
import 'order_dialogs.dart';
import 'order_navigation.dart';
import 'order_presentation.dart' show orderAddress;
import 'reschedule_screen.dart';
import 'schedule_screen.dart';
import 'specialist_presentation.dart';
import 'strings.dart';
import 'v31_work_theme.dart';

/// «График» (BZ-V3-060..069): the company's bookings by day with a row per specialist, by week and by month.
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key, required this.api, this.initialDay});
  final OrdersApi api;

  /// The day shown first; today in the service city when absent.
  final DateTime? initialDay;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> with LiveReload<CalendarScreen> {
  List<Order>? _orders;
  List<Specialist> _team = const [];
  Set<int> _workdays = const {};
  int _unread = 0;
  Object? _error;
  late DateTime _day = DateUtils.dateOnly(widget.initialDay ?? CityTime.now());
  CalendarMode _mode = CalendarMode.day;
  String? _specialist;
  bool _busy = false;

  @override
  Set<String> get liveTopics => const {RealtimeTopics.order, RealtimeTopics.membership, RealtimeTopics.availability};

  @override
  Future<void> liveReload() => _load();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    unawaited(_loadExtras());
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

  /// Team, company hours and the unread mark only enrich the view: a failure keeps what is known.
  Future<void> _loadExtras() async {
    Future<void> read<T>(Future<T> Function() call, void Function(T) store) async {
      try {
        final value = await call();
        if (mounted) setState(() => store(value));
      } catch (_) {}
    }

    await Future.wait([
      read(widget.api.specialists, (List<Specialist> v) => _team = v),
      read(widget.api.schedule, (List<WorkDay> v) => _workdays = {for (final d in v) d.weekday}),
      read(widget.api.notifications, (Feed v) => _unread = v.unread),
    ]);
  }

  void _say(String message) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

  Future<void> _open(Order order) async {
    await openBusinessOrder(context, api: widget.api, order: order);
    if (mounted) await _load();
  }

  /// One request at a time; the list is read again whatever the answer was.
  Future<void> _change(Future<void> Function() call) async {
    if (_busy) return;
    final s = Strings.of(context);
    _busy = true;
    try {
      await call();
    } on OrdersApiException catch (e) {
      if (mounted) _say(s[e.slotConflict ? 'slotConflict' : 'actionFailed']);
    } catch (_) {
      if (mounted) _say(s['actionFailed']);
    } finally {
      _busy = false;
    }
    if (mounted) await _load();
  }

  /// A tap on a block: an unassigned booking that can take a specialist goes straight to the picker.
  Future<void> _onBlock(Order order) async {
    final access = PartnerAccessScope.of(context);
    if (order.specialistId == null && order.canAssign && access.canDecideOrders) {
      return _change(() async {
        final picked = await chooseSpecialist(context, widget.api, order);
        if (picked != null) await widget.api.assign(order.id, picked.id);
      });
    }
    final choice = await showCalendarOrderSheet(context, order, canReschedule: order.canReschedule && access.canDecideOrders);
    if (!mounted || choice == null) return;
    if (choice == CalendarOrderChoice.open) return _open(order);
    await _change(() async {
      final slot = await pickSlot(context, widget.api, order);
      if (slot != null) await widget.api.reschedule(order.id, slot.slot, slot.reason);
    });
  }

  Future<void> _notifications() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => NotificationsScreen(api: widget.api)));
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) => V31WorkTheme(
    child: Builder(
      builder: (context) {
        final s = Strings.of(context);
        return Scaffold(
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ZV31AppBar.root(
                title: s['calTitle'],
                actions: [
                  ZV31IconButton(
                    key: const Key('calendar-notifications'),
                    glyph: ZV31Glyph.bell,
                    label: s['notificationsTitle'],
                    badge: _unread > 0,
                    onPressed: _notifications,
                  ),
                ],
              ),
              const WorkspaceSegments(padding: EdgeInsets.fromLTRB(20, 0, 20, 0)),
              Expanded(child: _body(context, s)),
            ],
          ),
        );
      },
    ),
  );

  Widget _body(BuildContext context, Strings s) {
    final orders = _orders;
    if (orders == null) {
      final e = _error;
      if (e == null) return const BizLoading();
      return isOfflineError(e)
          ? BizOfflineState(
              key: const Key('calendar-offline'),
              title: s['offlineTitle'],
              message: s['offlineStateBody'],
              retryLabel: s['retry'],
              onRetry: _load,
            )
          : BizErrorState(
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
    List<Order> ordersOn(DateTime date) => [
      for (final o in shown)
        if (DateUtils.isSameDay(o.slot, date)) o,
    ];
    void pick(DateTime date) => setState(() => _day = date);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.only(top: ZSpace.xs, bottom: ZSpace.lg),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: CalendarModeChips(mode: _mode, onMode: (mode) => setState(() => _mode = mode)),
          ),
          const SizedBox(height: ZSpace.xs),
          ...switch (_mode) {
            CalendarMode.day => _dayView(context, ordersOn, pick),
            CalendarMode.week => [
              CalendarWeek(
                day: _day,
                ordersOn: ordersOn,
                workdays: _workdays,
                onDay: pick,
                onOpenDay: (date) => setState(() {
                  _day = date;
                  _mode = CalendarMode.day;
                }),
              ),
            ],
            CalendarMode.month => [
              CalendarMonth(day: _day, count: (date) => ordersOn(date).length, onDay: pick),
              ..._monthAgenda(context, ordersOn(_day)),
            ],
          },
          const SizedBox(height: ZSpace.sm),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: TextButton.icon(
              key: const Key('calendar-hours'),
              icon: const Icon(Icons.schedule),
              label: Text(s['v2WorkingHours']),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ScheduleScreen(api: widget.api))),
            ),
          ),
        ],
      ),
    );
  }

  /// Unassigned first, then the active team and whoever else has a booking that day.
  List<TimelineRow> _rows(Strings s, List<Order> ofDay) {
    List<Order> of(String? id) => [for (final o in ofDay) if (o.specialistId == id) o];
    final names = <String, String>{
      for (final person in _team)
        if (person.active || of(person.id).isNotEmpty) person.id: person.name,
      for (final o in ofDay)
        if (o.specialistId != null && !_team.any((p) => p.id == o.specialistId)) o.specialistId!: o.specialistName ?? '—',
    };
    return [
      if (of(null).isNotEmpty) (id: null, name: s['calUnassigned'], orders: of(null)),
      for (final entry in names.entries) (id: entry.key, name: shortName(entry.value), orders: of(entry.key)),
    ];
  }

  String _who(Strings s, Order order) => order.specialistName == null ? s['calUnassigned'] : shortName(order.specialistName!);

  String _withAddress(Strings s, String lead, Order order) => order.street.trim().isEmpty ? lead : '$lead · ${orderAddress(s, order)}';

  List<Widget> _dayView(BuildContext context, List<Order> Function(DateTime) ordersOn, ValueChanged<DateTime> pick) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final ofDay = ordersOn(_day);
    final rows = _rows(s, ofDay);
    final chosen = rows.where((r) => r.id != null && r.id == _specialist).firstOrNull;
    final listed = chosen?.orders ?? ofDay;
    final count = '${listed.length} ${activityOrdersWord(s, listed.length)}';
    return [
      CalendarDayStrip(key: ValueKey(_day), day: _day, count: (date) => ordersOn(date).length, onDay: pick),
      const SizedBox(height: ZSpace.xs),
      CalendarTimeline(
        rows: rows,
        selected: chosen?.id,
        onSelect: (id) => setState(() => _specialist = _specialist == id ? null : id),
        onOrder: _onBlock,
      ),
      const Divider(height: 24, indent: 20, endIndent: 20),
      if (ofDay.isEmpty)
        BizEmptyState(key: const Key('calendar-empty'), title: s['v2NoOrdersDay'])
      else ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 8, 0),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('${chosen?.name ?? s['calAllStaff']} · $count', style: ZV31Text.section.copyWith(color: z.ink)),
              if (chosen != null)
                TextButton(key: const Key('calendar-all-staff'), onPressed: () => setState(() => _specialist = null), child: Text(s['calAllStaff'])),
            ],
          ),
        ),
        for (final (i, order) in listed.indexed) ...[
          if (i > 0) const Divider(indent: 20, endIndent: 20),
          _orderRow(
            order,
            _withAddress(
              s,
              chosen == null ? _who(s, order) : (endOf(order) == null ? '' : s['calUntil'].replaceAll('{time}', clockText(endOf(order)!))),
              order,
            ),
          ),
        ],
      ],
    ];
  }

  Widget _orderRow(Order order, String subtitle) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: CalendarOrderRow(
      key: Key('calendar-order-${order.id}'),
      order: order,
      subtitle: subtitle.startsWith(' · ') ? subtitle.substring(3) : subtitle,
      onTap: () => _open(order),
    ),
  );

  /// Under the grid: today and later days list the two nearest bookings, past days list them all.
  List<Widget> _monthAgenda(BuildContext context, List<Order> ofDay) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final now = CityTime.now();
    final upcoming = [for (final o in ofDay) if ((endOf(o) ?? o.slot).isAfter(now)) o];
    final listed = upcoming.isEmpty ? ofDay : upcoming.take(2).toList();
    final nearest = upcoming.isNotEmpty && ofDay.length > listed.length ? ', ${s['calNearest'].replaceAll('{n}', '${listed.length}')}' : '';
    return [
      const SizedBox(height: ZSpace.xs),
      if (ofDay.isEmpty)
        BizEmptyState(key: const Key('calendar-empty'), title: s['v2NoOrdersDay'])
      else ...[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Text(
            '${dayAndMonth(s, _day)} · ${ofDay.length} ${activityOrdersWord(s, ofDay.length)}$nearest',
            style: ZV31Text.subtitle.copyWith(color: z.ink),
          ),
        ),
        for (final (i, order) in listed.indexed) ...[
          if (i > 0) const Divider(indent: 20, endIndent: 20),
          _orderRow(order, _who(s, order)),
        ],
      ],
    ];
  }
}
