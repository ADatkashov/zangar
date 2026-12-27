import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'biz_chrome.dart';
import 'notifications_screen.dart';
import 'order_navigation.dart';
import 'order_presentation.dart';
import 'strings.dart';
import '../realtime/live_reload.dart';

/// «Последние заказы» of ref 41: the partner's own bookings filtered to one service,
/// newest job time first. The list endpoint has no service filter and no creation time,
/// so the filter runs here and each row shows the booked slot.
class ServiceRecentOrders extends StatefulWidget {
  const ServiceRecentOrders({super.key, required this.api, required this.serviceId});
  final OrdersApi api;
  final String serviceId;

  static const preview = 2;

  @override
  State<ServiceRecentOrders> createState() => _ServiceRecentOrdersState();
}

class _ServiceRecentOrdersState extends State<ServiceRecentOrders> with LiveReload<ServiceRecentOrders> {
  List<Order>? _orders;
  bool _failed = false;

  @override
  Future<void> liveReload() async {
    final all = await widget.api.list();
    final own = [for (final o in all) if (o.serviceId == widget.serviceId) o]..sort((a, b) => b.slot.compareTo(a.slot));
    if (mounted) setState(() { _orders = own; _failed = false; });
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final all = await widget.api.list();
      final own = [
        for (final o in all)
          if (o.serviceId == widget.serviceId) o,
      ]..sort((a, b) => b.slot.compareTo(a.slot));
      if (mounted) setState(() => _orders = own);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _open(Order order) async {
    await openBusinessOrder(context, api: widget.api, order: order, notificationsBuilder: (_) => NotificationsScreen(api: widget.api));
    if (mounted) await _load();
  }

  void _openAll(List<Order> orders) => Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => _ServiceOrdersScreen(api: widget.api, orders: orders)),
  );

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final z = ZangarColors.of(context);
    final orders = _orders;
    return ZCard(
      key: const Key('svc-recent-orders'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(s['svcRecentOrders'], style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              if (orders != null && orders.length > ServiceRecentOrders.preview)
                TextButton.icon(
                  key: const Key('svc-recent-all'),
                  onPressed: () => _openAll(orders),
                  icon: const Icon(Icons.chevron_right),
                  iconAlignment: IconAlignment.end,
                  label: Text(s['svcAllOrders']),
                ),
            ],
          ),
          const SizedBox(height: ZSpace.xs),
          if (_failed)
            Row(
              children: [
                Expanded(child: Text(s['svcRecentFailed'], style: theme.textTheme.bodyMedium?.copyWith(color: z.danger))),
                TextButton(key: const Key('svc-recent-retry'), onPressed: _load, child: Text(s['retry'])),
              ],
            )
          else if (orders == null)
            const ZSkeleton(height: 96)
          else if (orders.isEmpty)
            Text(s['svcRecentEmpty'], key: const Key('svc-recent-empty'), style: theme.textTheme.bodyMedium?.copyWith(color: z.muted))
          else
            for (final o in orders.take(ServiceRecentOrders.preview)) ...[
              Divider(height: 1, color: z.outline),
              _OrderRow(order: o, onTap: () => _open(o)),
            ],
        ],
      ),
    );
  }
}

/// Every order of the service, opened from «Все заказы».
class _ServiceOrdersScreen extends StatefulWidget {
  const _ServiceOrdersScreen({required this.api, required this.orders});
  final OrdersApi api;
  final List<Order> orders;

  @override
  State<_ServiceOrdersScreen> createState() => _ServiceOrdersScreenState();
}

class _ServiceOrdersScreenState extends State<_ServiceOrdersScreen> with LiveReload<_ServiceOrdersScreen> {
  late List<Order> orders = widget.orders;
  OrdersApi get api => widget.api;

  @override
  Future<void> liveReload() async {
    if (widget.orders.isEmpty) return;
    final serviceId = widget.orders.first.serviceId;
    final all = await api.list();
    if (mounted) setState(() => orders = [for (final o in all) if (o.serviceId == serviceId) o]..sort((a, b) => b.slot.compareTo(a.slot)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: BizAppBar(title: Text(Strings.of(context)['svcAllOrders'])),
    body: ListView.separated(
      key: const Key('svc-all-orders-screen'),
      padding: const EdgeInsets.all(ZSpace.md),
      itemCount: orders.length,
      separatorBuilder: (_, _) => Divider(height: 1, color: ZangarColors.of(context).outline),
      itemBuilder: (context, i) => _OrderRow(
        order: orders[i],
        onTap: () => openBusinessOrder(context, api: api, order: orders[i], notificationsBuilder: (_) => NotificationsScreen(api: api)),
      ),
    ),
  );
}

/// «Сегодня, 09:24» / «Вчера, 18:07» / «8 дек, 10:00».
String serviceOrderTime(Strings s, DateTime t, DateTime now) {
  final days = DateTime.utc(now.year, now.month, now.day).difference(DateTime.utc(t.year, t.month, t.day)).inDays;
  final months = s.lang == 'kk' ? monthsKk : s.lang == 'en' ? monthsEn : monthsRu;
  final day = days == 0
      ? s['svcToday']
      : days == 1
      ? s['svcYesterday']
      : '${t.day} ${months[t.month - 1]}';
  return '$day, ${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}

class _OrderRow extends StatelessWidget {
  const _OrderRow({required this.order, required this.onTap});
  final Order order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final z = ZangarColors.of(context);
    final price = priceText(s, order);
    final number = order.orderNumber.isEmpty
        ? null
        : Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(color: z.primaryContainer, borderRadius: BorderRadius.circular(999)),
            child: Text('#${order.orderNumber}', style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700)),
          );
    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(order.serviceTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
        Text(serviceOrderTime(s, order.slot, CityTime.now()), style: theme.textTheme.bodySmall?.copyWith(color: z.muted)),
      ],
    );
    final amount = price == null ? null : Text(price, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700));
    final status = ZStatusBadge(kind: kindOf(order.status), label: statusLabel(s, order.status));
    return InkWell(
      key: Key('svc-recent-${order.id}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: ZSpace.sm),
        child: LayoutBuilder(
          builder: (context, box) => box.maxWidth >= 420 && MediaQuery.textScalerOf(context).scale(10) <= 12
              ? Row(
                  children: [
                    if (number != null) ...[number, const SizedBox(width: ZSpace.sm)],
                    Expanded(child: title),
                    if (amount != null) ...[const SizedBox(width: ZSpace.sm), amount],
                    const SizedBox(width: ZSpace.sm),
                    status,
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    title,
                    const SizedBox(height: ZSpace.xs),
                    Wrap(
                      spacing: ZSpace.sm,
                      runSpacing: ZSpace.xs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [?number, ?amount, status],
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
