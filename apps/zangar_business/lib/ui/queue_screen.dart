import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'biz_chrome.dart';
import 'decline_screen.dart';
import 'order_navigation.dart';
import 'order_presentation.dart';
import 'notifications_screen.dart';
import 'specialist_picker.dart';
import 'strings.dart';

export 'order_presentation.dart';

/// The company's request queue, read from the server (tenant resolved server-side). Open orders first, ordered by time.
class QueueScreen extends StatefulWidget {
  const QueueScreen({super.key, required this.api, this.autoRefreshInterval});
  final OrdersApi api;

  /// Interim instead of push: when set by the app entrypoint, the list silently reloads on
  /// this interval and on app resume. Null (widget-test hosts) means manual refresh only.
  final Duration? autoRefreshInterval;

  @override
  State<QueueScreen> createState() => _QueueScreenState();
}

enum _OrderFilter { all, newOrders, inWork, waiting, completed, cancelled }

class _QueueScreenState extends State<QueueScreen> with WidgetsBindingObserver {
  Timer? _autoTimer;
  List<Order>? _orders;
  Object? _error;
  bool _loading = true;
  bool _working = false;
  _OrderFilter _filter = _OrderFilter.all;
  String _query = '';
  final _search = TextEditingController();

  @override
  void dispose() {
    _autoTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _search.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final resumed =
        state == AppLifecycleState.resumed &&
        widget.autoRefreshInterval != null;
    if (resumed) _silentLoad();
  }

  /// Timer/resume reload: keeps the current list on screen; a failure keeps the old data too
  /// (the next tick or a manual pull-to-refresh surfaces the honest error state).
  void _silentLoad() {
    if (_working || _orders == null) return;
    _load(silent: true);
  }

  /// Accepted by the company but not yet taken by a specialist.
  static const _waitingStatuses = {OrderStatus.confirmed, OrderStatus.assigned};

  bool _matchesFilter(Order order, [_OrderFilter? filter]) => switch (filter ??
      _filter) {
    _OrderFilter.all => true,
    _OrderFilter.newOrders => order.status == OrderStatus.pending,
    _OrderFilter.inWork => order.isOpen && !_waitingStatuses.contains(order.status) && order.status != OrderStatus.pending,
    _OrderFilter.waiting => _waitingStatuses.contains(order.status),
    _OrderFilter.completed => order.status == OrderStatus.completed,
    _OrderFilter.cancelled =>
      order.status == OrderStatus.cancelled ||
          order.status == OrderStatus.declined,
  };

  int _filterCount(List<Order> orders, _OrderFilter filter) =>
      orders.where((o) => _matchesFilter(o, filter)).length;

  bool _matchesQuery(Order order) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return order.orderNumber.toLowerCase().contains(q) ||
        order.serviceTitle.toLowerCase().contains(q) ||
        order.address.toLowerCase().contains(q) ||
        (order.specialistName?.toLowerCase().contains(q) ?? false);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final interval = widget.autoRefreshInterval;
    if (interval != null && interval > Duration.zero) {
      _autoTimer = Timer.periodic(interval, (_) => _silentLoad());
    }
    _load();
  }

  Future<void> _load({bool silent = false}) async {
    if (_working) return;
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final orders = await widget.api.list();
      if (!mounted) return;
      setState(() {
        _orders = orders;
        _loading = false;
      });
    } catch (e) {
      // silent reload failure: keep showing the current list
      if (!mounted || silent) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _open(Order o) async {
    if (_working) return;
    // Pending requests open the dedicated incoming-order decision screen (ref 17);
    // everything else opens the order detail as before.
    await openBusinessOrder(
      context,
      api: widget.api,
      order: o,
      notificationsBuilder: (_) => NotificationsScreen(api: widget.api),
    );
    if (mounted) _load(); // the list always reflects the server
  }

  Future<void> _run(Future<Order?> Function() action) async {
    if (_working || _loading) return;
    final s = Strings.of(context);
    setState(() => _working = true);
    var reload = false;
    try {
      final updated = await action();
      if (mounted && updated != null) {
        setState(
          () => _orders = [
            for (final order in _orders!)
              order.id == updated.id ? updated : order,
          ],
        );
      }
    } on OrdersApiException catch (error) {
      reload = error.invalidState || error.notFound;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error.slotConflict
                  ? s['slotConflict']
                  : reload
                  ? s['actionStale']
                  : s['actionFailed'],
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(s['actionFailed'])));
      }
    } finally {
      if (mounted) {
        setState(() => _working = false);
        if (reload) await _load();
      }
    }
  }

  Future<Order?> _decide(Order order, OrderAction action) async {
    if (action == OrderAction.decline) {
      final choice = await showDeclineScreen(context, order);
      if (choice == null || !mounted) return null;
      return widget.api.act(
        order.id,
        action,
        declineReason: choice.reason,
        declineComment: choice.comment,
      );
    }
    if (!mounted) return null;
    return widget.api.act(order.id, action);
  }

  Future<Order?> _assign(Order order) async {
    final specialists = await widget.api.specialists();
    if (!mounted) return null;
    final selected = await pickSpecialist(
      context,
      specialists,
      assignedId: order.specialistId,
      api: widget.api,
      slot: order.slot,
      order: order,
    );
    if (!mounted || selected == null) return null;
    return widget.api.assign(order.id, selected.id);
  }

  bool _searchOpen = false;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final hasOrders = _orders != null && _orders!.isNotEmpty;
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BizHeader(
            title: s['queue'],
            leftTitle: true,
            trailing: [
              IconButton(
                key: const Key('orders-search-toggle'),
                tooltip: s['ordersSearchHint'],
                onPressed: () => setState(() => _searchOpen = !_searchOpen),
                icon: const Icon(Icons.search, color: Colors.white),
              ),
              IconButton(
                key: const Key('refresh'),
                tooltip: s['refresh'],
                onPressed: _loading || _working ? null : _load,
                icon: const Icon(Icons.refresh, color: Colors.white),
              ),
            ],
            bottom: hasOrders ? _filters(s) : null,
          ),
          Expanded(child: _body(s)),
        ],
      ),
    );
  }

  Widget _filters(Strings s) {
    final orders = _orders!;
    final labels = {
      _OrderFilter.all: s['orderTabAll'],
      _OrderFilter.newOrders: s['orderTabNew'],
      _OrderFilter.inWork: s['orderTabInWork'],
      _OrderFilter.waiting: s['orderTabWaiting'],
      _OrderFilter.completed: s['orderTabCompleted'],
      _OrderFilter.cancelled: s['orderTabCancelled'],
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_searchOpen || _query.isNotEmpty) ...[
          BizSearchField(
            fieldKey: const Key('orders-search'),
            controller: _search,
            hint: s['ordersSearchHint'],
            onChanged: (value) => setState(() => _query = value),
          ),
          const SizedBox(height: ZSpace.sm),
        ],
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final filter in _OrderFilter.values) ...[
                _FilterPill(
                  key: Key('orders-filter-${filter.name}'),
                  label: labels[filter]!,
                  count: _filterCount(orders, filter),
                  selected: _filter == filter,
                  onTap: () => setState(() => _filter = filter),
                ),
                const SizedBox(width: ZSpace.xs + 2),
              ],
            ],
          ),
        ),
      ],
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
    final e = _error;
    if (e != null && _orders == null) {
      if (isOfflineError(e)) {
        return ZOfflineState(
          key: const Key('queue-offline'),
          title: s['offlineTitle'],
          message: s['offlineBody'],
          retryLabel: s['retry'],
          onRetry: _load,
        );
      }
      if (e is OrdersApiException && e.notPartner) {
        return ZStateView(
          key: const Key('not-linked'),
          icon: Icons.link_off,
          title: s['notLinkedTitle'],
          message: s['notLinkedBody'],
        );
      }
      return ZErrorState(
        key: const Key('queue-error'),
        title: s['loadFailedTitle'],
        message: s['loadFailedBody'],
        retryLabel: s['retry'],
        onRetry: _load,
      );
    }
    final orders = [..._orders!]
      ..sort((a, b) {
        final ac = a.isOpen ? 0 : 1, bc = b.isOpen ? 0 : 1;
        return ac != bc ? ac - bc : a.slot.compareTo(b.slot);
      });
    if (orders.isEmpty) {
      return ZEmptyState(
        key: const Key('queue-empty'),
        title: s['jobsEmptyTitle'],
        message: s['jobsEmptyBody'],
        actionLabel: s['refresh'],
        onAction: _load,
      );
    }
    final visible = orders
        .where((o) => _matchesFilter(o) && _matchesQuery(o))
        .toList();
    if (visible.isEmpty) {
      return ZEmptyState(
        key: const Key('orders-no-results'),
        title: s['ordersNoFilterResults'],
        message: s['ordersNoFilterBody'],
        actionLabel: s['refresh'],
        onAction: _load,
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(ZSpace.md),
        itemCount: visible.length,
        separatorBuilder: (_, _) => const SizedBox(height: ZSpace.md),
        itemBuilder: (context, i) => _orderCard(s, visible[i]),
      ),
    );
  }

  Widget _orderCard(Strings s, Order order) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final disabled = _working || _loading;
    final price = priceText(s, order);
    final text = theme.textTheme;
    return Material(
      key: Key('order-${order.id}'),
      color: colors.card,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: _working ? null : () => _open(order),
        child: Ink(
          decoration: BoxDecoration(
            color: ZangarColors.of(context).card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: colors.outline.withValues(alpha: .5)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x142A0C8C),
                blurRadius: 12,
                offset: Offset(0, 3),
              ),
            ],
          ),
          padding: const EdgeInsets.all(ZSpace.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: colors.primaryContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      serviceGlyph(order.serviceTitle),
                      color: colors.primary,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: ZSpace.sm + 2),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          order.orderNumber.isNotEmpty
                              ? '№${order.orderNumber}'
                              : order.serviceTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (order.orderNumber.isNotEmpty)
                          Text(
                            order.serviceTitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: ZSpace.xs),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 118),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        if (price != null)
                          Text(
                            price,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        const SizedBox(height: 6),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: ZStatusBadge(
                            kind: kindOf(order.status),
                            label: statusLabel(s, order.status),
                          ),
                        ),
                        if (order.urgent) ...[
                          const SizedBox(height: 4),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: ZStatusBadge(
                              kind: ZStatusKind.danger,
                              label: s['urgentOrder'],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  SizedBox(height: 52, child: Icon(Icons.chevron_right, color: colors.muted)),
                ],
              ),
              // Full width under the title, so a long address is not squeezed by the price column.
              Padding(
                padding: const EdgeInsets.only(left: 62, top: 4),
                child: _QueueFact(icon: Icons.location_on_outlined, value: order.address),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 62, top: 2),
                child: _QueueFact(icon: Icons.calendar_today_outlined, value: formatDayTime(s, order.slot)),
              ),
              if (order.canDecide && order.decisionDeadline != null) ...[
                const SizedBox(height: ZSpace.xs),
                DecisionDeadlineLabel(
                  key: Key('order-decision-deadline-${order.id}'),
                  deadline: order.decisionDeadline!,
                ),
              ],
              if (order.customerName != null) ...[
                const SizedBox(height: ZSpace.xs),
                _QueueFact(
                  icon: Icons.person_outline,
                  value: order.customerName!,
                ),
              ],
              if (order.cancelledBy != null) ...[
                const SizedBox(height: ZSpace.xs),
                Text(
                  cancelledByLabel(s, order),
                  key: Key('order-cancelled-by-${order.id}'),
                  style: TextStyle(color: colors.danger),
                ),
              ],
              if (cancelCategoryLabel(s, order) != null) ...[
                const SizedBox(height: ZSpace.xs),
                Text(
                  cancelCategoryLabel(s, order)!,
                  key: Key('order-cancel-category-${order.id}'),
                  style: TextStyle(color: colors.muted),
                ),
              ],
              if (order.specialistName != null) ...[
                const SizedBox(height: ZSpace.xs),
                Text(
                  '${s['specialist']}: ${order.specialistName}',
                  style: TextStyle(color: colors.muted),
                ),
              ],
              if (order.canDecide) ...[
                const SizedBox(height: ZSpace.sm),
                LayoutBuilder(
                  builder: (context, bounds) {
                    final confirm = FilledButton(
                      key: Key('queue-confirm-${order.id}'),
                      onPressed: disabled
                          ? null
                          : () =>
                                _run(() => _decide(order, OrderAction.confirm)),
                      child: Text(s['confirm'], textAlign: TextAlign.center),
                    );
                    final decline = OutlinedButton(
                      key: Key('queue-decline-${order.id}'),
                      onPressed: disabled
                          ? null
                          : () =>
                                _run(() => _decide(order, OrderAction.decline)),
                      child: Text(s['decline'], textAlign: TextAlign.center),
                    );
                    if (bounds.maxWidth >= 280 &&
                        MediaQuery.textScalerOf(context).scale(16) <= 20) {
                      return Row(
                        children: [
                          Expanded(child: confirm),
                          const SizedBox(width: ZSpace.sm),
                          Expanded(child: decline),
                        ],
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        confirm,
                        const SizedBox(height: ZSpace.xs),
                        decline,
                      ],
                    );
                  },
                ),
              ],
              if (order.status == OrderStatus.confirmed) ...[
                const SizedBox(height: ZSpace.sm),
                FilledButton(
                  key: Key('queue-assign-${order.id}'),
                  onPressed: disabled ? null : () => _run(() => _assign(order)),
                  child: Text(s['assign']),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    super.key,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? const Color(0xFF5B21D9) : Colors.white;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected ? Colors.white : Colors.white.withValues(alpha: .16),
          borderRadius: BorderRadius.circular(22),
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      color: fg,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(width: 6),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: selected
                          ? const Color(0xFFEDE3FE)
                          : Colors.white.withValues(alpha: .18),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1,
                      ),
                      child: Text(
                        '$count',
                        style: TextStyle(
                          color: fg,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _QueueFact extends StatelessWidget {
  const _QueueFact({required this.icon, required this.value});

  final IconData icon;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = ZangarColors.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: colors.primary),
        const SizedBox(width: ZSpace.sm),
        Expanded(
          child: Text(value, style: TextStyle(color: colors.muted)),
        ),
      ],
    );
  }
}
