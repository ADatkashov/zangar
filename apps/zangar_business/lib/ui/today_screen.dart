import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'order_screen.dart';
import 'queue_screen.dart' show kindOf, statusLabel;
import 'strings.dart';

/// Today's real numbers: orders, their states, the completion rate and the orders that need a decision.
/// The reference also shows revenue and an average check - the partner contract has no order price, so they are
/// deliberately not rendered instead of being faked.
class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key, required this.api, this.now});

  final OrdersApi api;

  /// Injected in tests; the app uses the device clock.
  final DateTime? now;

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  List<Order>? _orders;
  bool _failed = false;
  bool _loading = false;

  DateTime get _today => widget.now ?? DateTime.now();

  bool _isToday(Order order) {
    final t = _today;
    final at = order.slot;
    return at.year == t.year && at.month == t.month && at.day == t.day;
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final orders = await widget.api.list();
      if (!mounted) return;
      setState(() => _orders = orders);
    } catch (_) {
      if (!mounted) return;
      setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _open(Order order) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => OrderScreen(order: order, api: widget.api)));
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(s['todayTitle']),
        actions: [IconButton(key: const Key('refresh-today'), tooltip: s['refresh'], onPressed: _loading ? null : _load, icon: const Icon(Icons.refresh))],
      ),
      body: _body(s),
    );
  }

  Widget _body(Strings s) {
    if (_failed && _orders == null) {
      return ZErrorState(key: const Key('today-error'), title: s['todayFailed'], message: s['loadFailedBody'], retryLabel: s['retry'], onRetry: _load);
    }
    final all = _orders;
    if (all == null) return const Center(child: CircularProgressIndicator());
    final today = all.where(_isToday).toList();
    final waiting = today.where((order) => order.status == OrderStatus.pending).length;
    final inWork = today.where((order) => order.isOpen && order.status != OrderStatus.pending).length;
    final completed = today.where((order) => order.status == OrderStatus.completed).length;
    final cancelled = today.where((order) => order.status == OrderStatus.cancelled || order.status == OrderStatus.declined).length;
    final completion = today.isEmpty ? 0 : (completed * 100 / today.length).round();
    final attention = _attention(today);

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          Text(formatDay(s.lang, _today), style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: ZangarColors.of(context).muted)),
          const SizedBox(height: ZSpace.sm),
          _summaryCard(s, today.length, completion),
          const SizedBox(height: ZSpace.md),
          LayoutBuilder(
            builder: (context, bounds) {
              final width = (bounds.maxWidth - ZSpace.sm) / 2;
              return Wrap(
                spacing: ZSpace.sm,
                runSpacing: ZSpace.sm,
                children: [
                  _tile(s, width, Icons.play_circle_outline, inWork, s['todayInWork'], const Key('today-in-work')),
                  _tile(s, width, Icons.schedule, waiting, s['todayWaiting'], const Key('today-waiting')),
                  _tile(s, width, Icons.task_alt, completed, s['todayCompleted'], const Key('today-completed')),
                  _tile(s, width, Icons.cancel_outlined, cancelled, s['todayCancelled'], const Key('today-cancelled'), danger: true),
                ],
              );
            },
          ),
          const SizedBox(height: ZSpace.lg),
          if (today.isEmpty)
            ZEmptyState(key: const Key('today-empty'), title: s['todayEmptyTitle'], message: s['todayEmptyBody'], actionLabel: s['refresh'], onAction: _load)
          else if (attention.isEmpty)
            ZCard(
              key: const Key('today-all-good'),
              child: Row(
                children: [
                  const Icon(Icons.verified_outlined),
                  const SizedBox(width: ZSpace.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s['todayAllGoodTitle'], style: Theme.of(context).textTheme.titleMedium),
                        Text(s['todayAllGoodBody'], style: Theme.of(context).textTheme.bodySmall),
                      ],
                    ),
                  ),
                ],
              ),
            )
          else ...[
            Text('${s['todayAttention']} (${attention.length})', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: ZSpace.sm),
            for (final (:order, :reason) in attention)
              Padding(
                padding: const EdgeInsets.only(bottom: ZSpace.sm),
                child: ZCard(
                  key: Key('today-attention-${order.id}'),
                  onTap: () => _open(order),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(order.urgent ? Icons.priority_high : Icons.error_outline, color: ZangarColors.of(context).danger),
                      const SizedBox(width: ZSpace.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (order.orderNumber.isNotEmpty) Text('№ ${order.orderNumber}', style: Theme.of(context).textTheme.bodySmall),
                            Text(order.serviceTitle, style: Theme.of(context).textTheme.titleMedium),
                            const SizedBox(height: ZSpace.xs),
                            Text(reason, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).danger)),
                          ],
                        ),
                      ),
                      ZStatusBadge(kind: kindOf(order.status), label: statusLabel(s, order.status)),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  /// One row per order that needs a decision, earliest booking first; an urgent flag is a second reason for an order
  /// that is already waiting or unassigned.
  List<({Order order, String reason})> _attention(List<Order> today) {
    final s = Strings.of(context);
    final rows = <({Order order, String reason})>[];
    for (final order in today) {
      if (order.status == OrderStatus.pending) {
        rows.add((order: order, reason: order.urgent ? '${s['attentionPending']} · ${s['urgentOrder']}' : s['attentionPending']));
      } else if (order.status == OrderStatus.confirmed && order.specialistId == null) {
        rows.add((order: order, reason: order.urgent ? '${s['attentionNoSpecialist']} · ${s['urgentOrder']}' : s['attentionNoSpecialist']));
      }
    }
    rows.sort((a, b) => a.order.slot.compareTo(b.order.slot));
    return rows;
  }

  Widget _summaryCard(Strings s, int orders, int completion) {
    final text = Theme.of(context).textTheme;
    final colors = ZangarColors.of(context);
    return ZCard(
      key: const Key('today-summary'),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: ZSpace.md,
        runSpacing: ZSpace.sm,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(s['todayOrders'], style: text.titleMedium),
              Text('$orders', key: const Key('today-orders-count'), style: text.headlineMedium?.copyWith(color: colors.primary, fontWeight: FontWeight.w800)),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(s['todayCompletion'], style: text.bodySmall?.copyWith(color: colors.muted)),
              Text('$completion%', key: const Key('today-completion'), style: text.titleLarge),
            ],
          ),
        ],
      ),
    );
  }

  Widget _tile(Strings s, double width, IconData icon, int value, String label, Key key, {bool danger = false}) {
    final colors = ZangarColors.of(context);
    return ZCard(
      key: key,
      padding: const EdgeInsets.all(ZSpace.sm),
      child: SizedBox(
        width: width - ZSpace.md - ZSpace.sm,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: danger ? colors.danger : colors.primary),
            const SizedBox(height: ZSpace.xs),
            Text('$value', style: Theme.of(context).textTheme.titleLarge),
            Text(label, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
