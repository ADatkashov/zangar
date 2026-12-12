import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import '../services/services_api.dart';
import 'order_screen.dart';
import 'schedule_screen.dart';
import 'strings.dart';
import 'today_screen.dart';

class OverviewScreen extends StatefulWidget {
  const OverviewScreen({
    super.key,
    required this.api,
    required this.services,
    required this.openQueue,
    required this.openServices,
    required this.openTeam,
    required this.openProfile,
    required this.openNotifications,
  });

  final OrdersApi api;
  final ServicesApi services;
  final VoidCallback openQueue;
  final VoidCallback openServices;
  final VoidCallback openTeam;
  final VoidCallback openProfile;
  final VoidCallback openNotifications;

  @override
  State<OverviewScreen> createState() => _OverviewScreenState();
}

typedef _Overview = ({
  List<Order> orders,
  List<OfferService> services,
  List<Specialist> team,
});

class _OverviewScreenState extends State<OverviewScreen> {
  late Future<_Overview> _snapshot = _fetch();

  Future<_Overview> _fetch() async {
    final (orders, services, team) = await (
      widget.api.list(),
      widget.services.list(),
      widget.api.specialists(),
    ).wait;
    return (orders: orders, services: services, team: team);
  }

  Future<void> _refresh() async {
    final request = _fetch();
    setState(() {
      _snapshot = request;
    });
    try {
      await request;
    } catch (_) {
      // FutureBuilder renders the failure and provides a retry.
    }
  }

  Future<void> _openOrder(Order order) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OrderScreen(order: order, api: widget.api),
      ),
    );
    if (mounted) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: Icon(Icons.storefront_outlined, color: theme.colorScheme.primary),
        titleSpacing: 0,
        title: Text(s['appName']),
        actions: [
          IconButton(
            key: const Key('open-today'),
            tooltip: s['todayTitle'],
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => TodayScreen(api: widget.api)),
            ),
            icon: const Icon(Icons.insights_outlined),
          ),
          IconButton(
            key: const Key('tab-notifications'),
            tooltip: s['notificationsTitle'],
            onPressed: widget.openNotifications,
            icon: const Icon(Icons.notifications_outlined),
          ),
          IconButton(
            tooltip: s['account'],
            onPressed: widget.openProfile,
            icon: const Icon(Icons.business_outlined),
          ),
        ],
      ),
      body: FutureBuilder<_Overview>(
        future: _snapshot,
        builder: (context, snapshot) {
          final data = snapshot.data;
          if (snapshot.connectionState == ConnectionState.waiting && data == null) {
            return ListView(
              padding: const EdgeInsets.all(ZSpace.md),
              children: [
                for (var i = 0; i < 3; i++)
                  const Padding(
                    padding: EdgeInsets.only(bottom: ZSpace.md),
                    child: ZSkeleton(height: 100),
                  ),
              ],
            );
          }
          if (snapshot.hasError || data == null) {
            return ZErrorState(
              title: s['overviewFailed'],
              message: s['loadFailedBody'],
              retryLabel: s['retry'],
              onRetry: _refresh,
            );
          }

          final pending = data.orders.where((order) => order.canDecide).toList()
            ..sort((a, b) => a.slot.compareTo(b.slot));
          final active = data.orders.where((order) => order.isOpen && !order.canDecide);
          final completed = data.orders.where((order) => order.status == OrderStatus.completed);
          final available = data.team.where((person) => person.linked && person.active && person.available);

          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(ZSpace.md),
              children: [
                Text(s['organizationServices'], style: theme.textTheme.titleLarge),
                const SizedBox(height: ZSpace.sm),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: ActionChip(
                    avatar: const Icon(Icons.home_repair_service_outlined),
                    label: Text(s['homeServices']),
                    onPressed: widget.openServices,
                  ),
                ),
                const SizedBox(height: ZSpace.lg),
                ZCard(
                  onTap: widget.openQueue,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s['queue'], style: theme.textTheme.titleMedium),
                      const SizedBox(height: ZSpace.sm),
                      _metric(context, s['newRequests'], pending.length),
                      _metric(context, s['activeOrders'], active.length),
                      _metric(context, s['completedOrders'], completed.length),
                    ],
                  ),
                ),
                const SizedBox(height: ZSpace.sm),
                ZCard(
                  onTap: widget.openServices,
                  child: _metric(
                    context,
                    s['activeServices'],
                    data.services.where((service) => service.active).length,
                  ),
                ),
                const SizedBox(height: ZSpace.lg),
                Text(s['newRequests'], style: theme.textTheme.titleLarge),
                const SizedBox(height: ZSpace.sm),
                if (pending.isEmpty)
                  ZCard(child: Center(child: Text(s['noNewRequests']))),
                for (final order in pending.take(3))
                  Padding(
                    padding: const EdgeInsets.only(bottom: ZSpace.sm),
                    child: ZCard(
                      onTap: () => _openOrder(order),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(order.serviceTitle, style: theme.textTheme.titleMedium),
                          const SizedBox(height: ZSpace.xs),
                          Text(formatWhen(s.lang, order.slot)),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: ZSpace.lg),
                Text(s['team'], style: theme.textTheme.titleLarge),
                const SizedBox(height: ZSpace.sm),
                ZCard(
                  onTap: widget.openTeam,
                  child: _metric(context, s['availableTeam'], available.length),
                ),
                const SizedBox(height: ZSpace.sm),
                ZCard(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ScheduleScreen(api: widget.api),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.calendar_month_outlined),
                      const SizedBox(width: ZSpace.md),
                      Expanded(child: Text(s['scheduleTitle'])),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _metric(BuildContext context, String title, int value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: ZSpace.xs),
      child: Row(
        children: [
          Expanded(child: Text(title)),
          const SizedBox(width: ZSpace.sm),
          Text('$value', style: Theme.of(context).textTheme.titleMedium),
        ],
      ),
    );
  }
}
