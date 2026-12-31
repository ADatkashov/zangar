import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'biz_chrome.dart';
import 'orders_scope.dart';
import 'price_format.dart';
import 'service_cover.dart';
import 'service_recent_orders.dart';
import 'service_views_chart.dart';
import 'strings.dart';
import '../realtime/live_reload.dart';

/// Service statistics (ref 41): views, orders, completed, revenue and the daily views
/// series for 7/30/90 days from `GET /partner/services/{id}/analytics`, then the latest
/// partner bookings of this service. Not in the contract and therefore not shown:
/// «Сегодня»/custom ranges, order-start clicks and previous-period deltas.
class ServiceStatsScreen extends StatefulWidget {
  const ServiceStatsScreen({super.key, required this.api, required this.offer, this.categoryName});
  final ServicesApi api;
  final OfferService offer;
  final String? categoryName;

  @override
  State<ServiceStatsScreen> createState() => _ServiceStatsScreenState();
}

class _ServiceStatsScreenState extends State<ServiceStatsScreen> with LiveReload<ServiceStatsScreen> {
  static const periods = [7, 30, 90];
  int _days = 30;
  ServiceAnalytics? _data;
  bool _failed = false;

  @override
  Set<String> get liveTopics => const {RealtimeTopics.order};

  @override
  Future<void> liveReload() async {
    final days = _days;
    final data = await widget.api.analytics(widget.offer.id, days: days);
    if (mounted && days == _days) setState(() { _data = data; _failed = false; });
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final days = _days;
    setState(() {
      _data = null;
      _failed = false;
    });
    try {
      final data = await widget.api.analytics(widget.offer.id, days: days);
      if (mounted && days == _days) setState(() => _data = data);
    } catch (_) {
      if (mounted && days == _days) setState(() => _failed = true);
    }
  }

  Widget _tile(IconData icon, String label, String? value, Key key) {
    final theme = Theme.of(context);
    final z = ZangarColors.of(context);
    return Expanded(
      child: Container(
        key: key,
        padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: 10),
        decoration: BoxDecoration(color: z.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: z.outline.withValues(alpha: .6))),
        child: Row(
          children: [
            Icon(icon, color: z.primary, size: 28),
            const SizedBox(width: ZSpace.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall?.copyWith(color: z.muted)),
                  Text(value ?? '—', maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final z = ZangarColors.of(context);
    final o = widget.offer;
    final d = _data;
    String? num(int? v) => v == null ? null : formatCount(v);
    final orders = OrdersScope.maybeOf(context);
    final label = o.archived
        ? s['svcStatusArchived']
        : o.awaitsModeration
        ? s['svcStatusModeration']
        : o.active
        ? s['svcPublishedPill']
        : s['svcHiddenPill'];
    return Scaffold(
      appBar: BizAppBar(title: Text(s['svcStatsTitle'])),
      body: ListView(
        key: const Key('service-stats-screen'),
        padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, ZSpace.lg),
        children: [
          ZCard(
            child: Row(
              children: [
                ServiceCover(url: o.imageUrl, size: 104),
                const SizedBox(width: ZSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(o.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                      const SizedBox(height: ZSpace.xs),
                      ZStatusBadge(kind: o.active && !o.archived && !o.awaitsModeration ? ZStatusKind.success : ZStatusKind.neutral, label: label),
                      if (widget.categoryName != null) ...[
                        const SizedBox(height: ZSpace.xs),
                        Row(
                          children: [
                            Icon(Icons.layers_outlined, color: z.primary, size: 18),
                            const SizedBox(width: 6),
                            Flexible(child: Text(widget.categoryName!, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium?.copyWith(color: z.muted))),
                          ],
                        ),
                      ],
                      const SizedBox(height: ZSpace.xs),
                      Text(formatPrice(o.priceFrom), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          Row(
            children: [
              for (final p in periods) ...[
                Expanded(
                  child: ChoiceChip(
                    key: Key('svc-stats-period-$p'),
                    selected: _days == p,
                    showCheckmark: false,
                    label: SizedBox(width: double.infinity, child: Text(s['svcDays$p'], textAlign: TextAlign.center)),
                    labelStyle: TextStyle(fontWeight: FontWeight.w600, color: _days == p ? theme.colorScheme.onPrimary : z.ink),
                    selectedColor: z.primary,
                    backgroundColor: z.card,
                    side: BorderSide(color: _days == p ? Colors.transparent : z.outline),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    onSelected: (_) {
                      if (_days == p) return;
                      setState(() => _days = p);
                      _load();
                    },
                  ),
                ),
                if (p != periods.last) const SizedBox(width: ZSpace.sm),
              ],
            ],
          ),
          const SizedBox(height: ZSpace.md),
          if (_failed)
            ZErrorState(key: const Key('svc-stats-failed'), title: s['svcStatsLoadFailed'], message: s['loadFailedBody'], retryLabel: s['retry'], onRetry: _load)
          else ...[
            Row(
              children: [
                _tile(Icons.visibility_outlined, s['svcViews'], num(d?.views), const Key('svc-stats-views')),
                const SizedBox(width: ZSpace.sm),
                _tile(Icons.task_alt, s['svcCompleted'], num(d?.completed), const Key('svc-stats-completed')),
              ],
            ),
            const SizedBox(height: ZSpace.sm),
            Row(
              children: [
                _tile(Icons.event_available_outlined, s['svcOrdersTile'], num(d?.orders), const Key('svc-stats-orders')),
                const SizedBox(width: ZSpace.sm),
                _tile(Icons.payments_outlined, s['svcRevenue'], d == null ? null : d.revenueTenge == null ? '—' : formatPrice(d.revenueTenge!), const Key('svc-stats-revenue')),
              ],
            ),
            const SizedBox(height: ZSpace.md),
            ZCard(
              key: const Key('svc-stats-chart'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s['svcViewsByDay'], style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: ZSpace.sm),
                  if (d == null)
                    const ZSkeleton(height: 150)
                  else ...[
                    ServiceViewsChart(daily: d.daily),
                    if (d.views == 0) ...[
                      const SizedBox(height: ZSpace.xs),
                      Text(s['svcStatsNoViews'], key: const Key('svc-stats-no-views'), style: theme.textTheme.bodySmall?.copyWith(color: z.muted)),
                    ],
                  ],
                ],
              ),
            ),
          ],
          if (orders != null) ...[
            const SizedBox(height: ZSpace.md),
            ServiceRecentOrders(api: orders, serviceId: o.id),
          ],
          const SizedBox(height: ZSpace.md),
          Container(
            padding: const EdgeInsets.all(ZSpace.md),
            decoration: BoxDecoration(color: z.primaryContainer, borderRadius: BorderRadius.circular(16)),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, color: z.primary, size: 22),
                const SizedBox(width: ZSpace.sm),
                Expanded(child: Text(s['svcStatsNote'], style: theme.textTheme.bodyMedium)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Thousands grouped with a space, no currency sign.
String formatCount(int v) => formatPrice(v).replaceAll(' ₸', '');
