import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'biz_states.dart';
import '../services/services_api.dart';
import 'orders_scope.dart';
import 'price_format.dart';
import 'service_recent_orders.dart';
import 'service_v31.dart';
import 'service_views_chart.dart';
import 'strings.dart';
import '../realtime/live_reload.dart';

/// Service statistics (BZ-V3-102): views, orders, completed, revenue and the daily views
/// series for 7/30/90 days from `GET /partner/services/{id}/analytics`, then the latest
/// partner bookings of this service.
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

  Widget _tile(BuildContext context, String label, String? value, Key key) {
    final z = ZV31.of(context);
    return Expanded(
      child: Container(
        key: key,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(border: Border.all(color: z.divider), borderRadius: BorderRadius.circular(z.radiusControl)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value ?? '—', style: ZV31Text.title.copyWith(color: z.ink)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _periods(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusControl)),
      child: Row(
        children: [
          for (final p in periods)
            Expanded(
              child: Semantics(
                selected: _days == p,
                button: true,
                child: InkWell(
                  key: Key('svc-stats-period-$p'),
                  borderRadius: BorderRadius.circular(z.radiusControl),
                  onTap: () {
                    if (_days == p) return;
                    setState(() => _days = p);
                    _load();
                  },
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    alignment: Alignment.center,
                    decoration: _days == p
                        ? BoxDecoration(color: z.surface, border: Border.all(color: z.controlBorder), borderRadius: BorderRadius.circular(z.radiusControl))
                        : null,
                    child: Text(s['svcDays$p'], textAlign: TextAlign.center, style: ZV31Text.captionStrong.copyWith(color: _days == p ? z.ink : z.inkMuted)),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ServicePage(title: Strings.of(context)['svcStatsTitle'], builder: _body);

  Widget _body(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final o = widget.offer;
    final d = _data;
    String? num(int? v) => v == null ? null : formatCount(v);
    final orders = OrdersScope.maybeOf(context);
    return ListView(
      key: const Key('service-stats-screen'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        _periods(context),
        const SizedBox(height: 12),
        if (_failed)
          BizErrorState(key: const Key('svc-stats-failed'), title: s['svcStatsLoadFailed'], message: s['loadFailedBody'], retryLabel: s['retry'], onRetry: _load)
        else ...[
          Row(
            children: [
              _tile(context, s['svcViews'], num(d?.views), const Key('svc-stats-views')),
              const SizedBox(width: 12),
              _tile(context, s['svcOrdersTile'], num(d?.orders), const Key('svc-stats-orders')),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _tile(context, s['svcCompleted'], num(d?.completed), const Key('svc-stats-completed')),
              const SizedBox(width: 12),
              _tile(context, s['svcRevenue'], d?.revenueTenge == null ? null : formatPrice(d!.revenueTenge!), const Key('svc-stats-revenue')),
            ],
          ),
          const SizedBox(height: 20),
          Column(
            key: const Key('svc-stats-chart'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(s['svcViewsByDay'], style: ZV31Text.section.copyWith(color: z.ink)),
              const SizedBox(height: 16),
              if (d == null)
                const ZSkeleton(height: 150)
              else ...[
                ServiceViewsChart(daily: d.daily),
                if (d.views == 0) ...[
                  const SizedBox(height: 4),
                  Text(s['svcStatsNoViews'], key: const Key('svc-stats-no-views'), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                ],
              ],
            ],
          ),
          const SizedBox(height: 12),
          Text(s['svcStatsNote'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
        ],
        if (orders != null) ...[
          const SizedBox(height: 16),
          ServiceRecentOrders(api: orders, serviceId: o.id),
        ],
      ],
    );
  }
}

/// Thousands grouped with a space, no currency sign.
String formatCount(int v) => formatPrice(v).replaceAll(' ₸', '');
