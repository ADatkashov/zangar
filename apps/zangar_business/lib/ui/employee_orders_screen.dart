import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'biz_states.dart';
import '../orders/models.dart';
import '../orders/orders_api.dart';
import '../realtime/live_reload.dart';
import 'employee_order_card.dart';
import 'order_screen.dart';
import 'strings.dart';
import 'team_v31.dart';

enum _OrdersTab { all, active, completed, cancelled }

/// The orders of one specialist (BZ-V3-080): tab chips with counts and the orders with their
/// partner-contract price when present. Read from the partner list and filtered by `specialistId`.
class EmployeeOrdersScreen extends StatefulWidget {
  const EmployeeOrdersScreen({super.key, required this.api, required this.specialist});

  final OrdersApi api;
  final Specialist specialist;

  @override
  State<EmployeeOrdersScreen> createState() => _EmployeeOrdersScreenState();
}

class _EmployeeOrdersScreenState extends State<EmployeeOrdersScreen> with LiveReload<EmployeeOrdersScreen> {
  List<Order>? _orders;
  Object? _error;
  bool _loading = true;
  _OrdersTab _tab = _OrdersTab.all;

  @override
  Set<String> get liveTopics => const {RealtimeTopics.order};

  @override
  Future<void> liveReload() => _load();

  @override
  void initState() {
    super.initState();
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
        _orders = [
          for (final order in all)
            if (order.specialistId == widget.specialist.id) order,
        ];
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

  bool _in(_OrdersTab tab, Order order) => switch (tab) {
    _OrdersTab.all => true,
    _OrdersTab.active => order.isOpen,
    _OrdersTab.completed => order.status == OrderStatus.completed,
    // The reference has no separate "declined" tab: a declined request is shown as cancelled.
    _OrdersTab.cancelled => order.status == OrderStatus.cancelled || order.status == OrderStatus.declined,
  };

  Future<void> _open(Order order) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OrderScreen(order: order, api: widget.api),
      ),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return TeamPage(
      title: s['employeeOrdersOf'].replaceAll('{name}', widget.specialist.name),
      trailing: IconButton(
        key: const Key('employee-orders-refresh'),
        tooltip: s['refresh'],
        onPressed: _loading ? null : _load,
        icon: const Icon(Icons.refresh),
      ),
      builder: _body,
    );
  }

  Widget _body(BuildContext context) {
    final s = Strings.of(context);
    final all = _orders ?? const <Order>[];
    final shown = [
      for (final order in all)
        if (_in(_tab, order)) order,
    ]..sort((a, b) => b.slot.compareTo(a.slot));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final tab in _OrdersTab.values)
                TeamChip(
                  key: Key('employee-orders-tab-${tab.name}'),
                  label: '${_tabLabel(s, tab)} (${all.where((order) => _in(tab, order)).length})',
                  selected: _tab == tab,
                  onTap: () => setState(() => _tab = tab),
                ),
            ],
          ),
        ),
        Expanded(child: _listBody(s, shown)),
      ],
    );
  }

  Widget _listBody(Strings s, List<Order> shown) {
    if (_loading && _orders == null) {
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          for (var i = 0; i < 3; i++) const Padding(padding: EdgeInsets.only(bottom: 12), child: ZSkeleton(height: 72)),
        ],
      );
    }
    if (_error != null && _orders == null) {
      return BizErrorState(
        key: const Key('employee-orders-error'),
        title: s['loadFailedTitle'],
        message: s['loadFailedBody'],
        retryLabel: s['retry'],
        onRetry: _load,
      );
    }
    if (shown.isEmpty) {
      return BizEmptyState(
        key: const Key('employee-orders-empty'),
        title: s['employeeOrdersEmptyTitle'],
        message: s['employeeOrdersEmptyBody'],
        actionLabel: s['refresh'],
        onAction: _load,
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        itemCount: shown.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (_, i) => EmployeeOrderCard(
          key: Key('employee-order-${shown[i].id}'),
          order: shown[i],
          onTap: () => _open(shown[i]),
        ),
      ),
    );
  }

  String _tabLabel(Strings s, _OrdersTab tab) => switch (tab) {
    _OrdersTab.all => s['orderTabAll'],
    _OrdersTab.active => s['orderTabActive'],
    _OrdersTab.completed => s['orderTabCompleted'],
    _OrdersTab.cancelled => s['orderTabCancelled'],
  };
}
