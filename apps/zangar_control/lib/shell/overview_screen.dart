import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_realtime/zangar_realtime.dart';
import 'package:zangar_design/zangar_design.dart';

import '../catalog/catalog_api.dart';
import '../disputes/disputes_api.dart';
import '../orders/orders_api.dart';
import '../partners/partners_api.dart';
import '../realtime/live.dart';
import '../support/support_api.dart';
import '../ui/access_denied_screen.dart';
import '../ui/strings.dart';
import '../ui/v2_blocks.dart';
import 'overview_hero.dart';
import 'overview_stats.dart';
import 'overview_data.dart';
import '../events/events_api.dart';
import '../events/events_screen.dart';
import 'insights_api.dart';
import 'overview_charts.dart';
import 'overview_insights.dart';
import 'overview_kpis.dart';
import 'overview_queues.dart';
import '../net/server_caps.dart';

/// Dashboard (slot 006): KPIs and attention queues from the existing control lists.
/// Prefer the server snapshot. Older servers can still render bounded list counts.
class OverviewScreen extends StatefulWidget {
  const OverviewScreen({
    super.key,
    required this.disputes,
    required this.support,
    this.orders,
    this.partners,
    this.catalog,
    required this.onDisputes,
    required this.onSupport,
    this.onOrders,
    this.quick = const [],
  });

  final DisputesApi disputes;
  final SupportApi support;
  final ControlOrdersApi? orders;
  final PartnersApi? partners;
  final CatalogApi? catalog;
  final VoidCallback onDisputes;
  final VoidCallback onSupport;
  final VoidCallback? onOrders;
  final List<QuickAction> quick;

  @override
  State<OverviewScreen> createState() => _OverviewScreenState();
}

class _OverviewScreenState extends State<OverviewScreen> {
  late OverviewData _data;

  /// (length in days, days ago, chip key, label key) — ref 060 period pills.
  static const _periods = <(int, int, String, String)>[
    (1, 0, 'period-today', 'periodToday'),
    (1, 1, 'period-yesterday', 'periodYesterday'),
    (7, 0, 'period-week', 'periodWeek'),
    (30, 0, 'period-month', 'periodMonth'),
  ];
  int _periodIndex = 0;

  /// Null when the server (or this client) has no insights; the cards then show an honest absence.
  Future<DashboardInsights?> _insights() async {
    final api = widget.orders;
    if (api is! InsightsApi) return null;
    try {
      return await (api as InsightsApi).insights(
        days: _period.$1,
        ago: _period.$2,
      );
    } catch (_) {
      return null;
    }
  }

  (int, int) get _period =>
      (_periods[_periodIndex].$1, _periods[_periodIndex].$2);

  late DateTime _asOf;

  String _rangeLabel(DateTime asOf) {
    final (days, ago) = _period;
    final (:start, :end) = dashboardDates(asOf, days, ago);
    String fmt(DateTime d) =>
        '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
    return start == end ? fmt(start) : '${fmt(start)} – ${fmt(end)}';
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  late Future<DashboardInsights?> _insightsFuture;

  /// Grows on the operator's own refresh: only that one rebuilds the dashboard from skeletons.
  int _generation = 0;

  OverviewData _read() => OverviewData(
    disputesApi: widget.disputes,
    supportApi: widget.support,
    ordersApi: widget.orders,
    catalogApi: widget.catalog,
    partnersApi: widget.partners,
  );

  void _load() {
    _generation++;
    _insightsFuture = _insights();
    _asOf = almatyWallNow(DateTime.now());
    _data = _read();
  }

  Future<void> _refreshLive() async {
    final shown = _data;
    final period = _periodIndex;
    final fresh = _read();
    final insightsRead = _insights();
    final next = await fresh.settledOver(shown);
    final insights = await insightsRead;
    if (!mounted || next == null || !identical(shown, _data)) return;
    setState(() {
      _asOf = almatyWallNow(DateTime.now());
      _data = next;
      // The period chosen meanwhile has its own read; a failed one keeps the cards as they are.
      if (period == _periodIndex && insights != null) _insightsFuture = SynchronousFuture(insights);
    });
  }

  @override
  Widget build(BuildContext context) =>
      RealtimeRefresh(topics: LiveTopics.everything, onRefresh: _refreshLive, child: _dashboard());

  Widget _dashboard() => FutureBuilder<DashboardSummary?>(
    key: ValueKey(_generation),
    future: _data.summary,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                onPressed: () => setState(_load),
                icon: const Icon(Icons.refresh),
                tooltip: Strings.of(context)['refresh'],
              ),
            ),
            const Expanded(
              child: AccessDeniedScreen(key: Key('dashboard-forbidden')),
            ),
          ],
        );
      }
      return _overview(context, snapshot.data);
    },
  );

  Widget _overview(BuildContext context, DashboardSummary? summary) {
    final asOf = summary?.asOf ?? _asOf;
    final report = summary == null
        ? null
        : summarizeBuckets(summary.buckets, _period.$1, _period.$2);
    final s = Strings.of(context);
    final desktop = MediaQuery.sizeOf(context).width >= 960;
    final chips = [
      for (var i = 0; i < _periods.length; i++)
        ChoiceChip(
          key: Key(_periods[i].$3),
          showCheckmark: false,
          label: Text(s[_periods[i].$4]),
          selected: _periodIndex == i,
          onSelected: (_) => setState(() {
            _periodIndex = i;
            _insightsFuture = _insights();
          }),
        ),
    ];
    final range = Text(
      _rangeLabel(asOf),
      key: const Key('period-range'),
      style: Theme.of(context).textTheme.bodySmall,
    );
    final refresh = IconButton(
      key: const Key('overview-refresh'),
      onPressed: () => setState(_load),
      icon: const Icon(Icons.refresh),
      tooltip: s['refresh'],
    );
    final charts = <Widget>[
      FutureBuilder<List<ControlOrder>?>(
        future: _data.orders,
        builder: (context, snapshot) => OverviewCharts(
          orders: snapshot.data,
          period: _period,
          now: asOf,
          report: report,
          loaded: snapshot.connectionState == ConnectionState.done,
        ),
      ),
      const SizedBox(height: ZSpace.md),
    ];
    return ListView(
      key: const Key('overview-scroll'),
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        FutureBuilder<List<ControlOrder>?>(
          future: _data.orders,
          builder: (context, snapshot) => HomeHero(orders: snapshot.data, onOrders: widget.onOrders),
        ),
        const SizedBox(height: ZSpace.md),
        if (!desktop)
          // Chips get the full width (they scroll); the range and refresh sit on their own line so they never overlap.
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SingleChildScrollView(
                key: const Key('period-chips'),
                scrollDirection: Axis.horizontal,
                child: Row(spacing: ZSpace.xs, children: chips),
              ),
              Row(
                children: [
                  Expanded(child: range),
                  refresh,
                ],
              ),
            ],
          )
        else
          Wrap(
            spacing: ZSpace.sm,
            runSpacing: ZSpace.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ...chips,
              Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 10,
                  horizontal: 12,
                ),
                decoration: BoxDecoration(
                  color: ZangarColors.of(context).card,
                  border: Border.all(color: ZangarColors.of(context).outline),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.calendar_today_outlined, size: 16),
                    const SizedBox(width: ZSpace.sm),
                    Flexible(child: range),
                  ],
                ),
              ),
              refresh,
            ],
          ),
        if (widget.orders is EventsApi)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const Key('open-events'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      EventsScreen(api: widget.orders! as EventsApi),
                ),
              ),
              icon: const Icon(Icons.notifications_none),
              label: Text(s['evOpen']),
            ),
          ),
        const SizedBox(height: ZSpace.md),
        Text(s['dashIndicators'], style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: ZSpace.sm),
        FutureBuilder<List<ControlOrder>?>(
          future: _data.orders,
          builder: (context, snapshot) => OverviewKpis(
            ordersFuture: snapshot,
            attention: summary?.needsAttention,
            clients: _data.clients,
            partners: _data.partners,
            period: _period,
            now: asOf,
            report: report,
            onOrders: widget.onOrders,
          ),
        ),
        const SizedBox(height: ZSpace.md),
        if (desktop) ...charts,
        if (widget.quick.isNotEmpty) ...[
          QuickActions(title: s['dashQuickActions'], keyPrefix: 'overview-quick-', actions: widget.quick),
          const SizedBox(height: ZSpace.md),
        ],
        Text(s['dashQueues'], style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: ZSpace.sm),
        LayoutBuilder(
          builder: (context, bounds) {
            final cardWidth = bounds.maxWidth >= 640
                ? (bounds.maxWidth - ZSpace.md) / 2
                : bounds.maxWidth;
            return Wrap(
              spacing: ZSpace.md,
              runSpacing: ZSpace.md,
              children: [
                SizedBox(
                  width: cardWidth,
                  child: QueueSummary(
                    key: const Key('overview-disputes'),
                    title: s['queue'],
                    icon: Icons.flag_outlined,
                    count: _data.disputes,
                    limit: ServerCaps.disputes,
                    onTap: widget.onDisputes,
                  ),
                ),
                SizedBox(
                  width: cardWidth,
                  child: QueueSummary(
                    key: const Key('overview-support'),
                    title: s['supportQueue'],
                    icon: Icons.support_agent_outlined,
                    count: _data.support,
                    limit: ServerCaps.support,
                    onTap: widget.onSupport,
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: ZSpace.md),
        OverviewInsights(key: ValueKey(_periodIndex), future: _insightsFuture),
        if (!desktop) ...charts,
        FutureBuilder<List<ControlOrder>?>(
          future: _data.orders,
          builder: (context, snapshot) => LatestOrders(
            orders: snapshot.data,
            loaded: snapshot.connectionState == ConnectionState.done,
            onTap: widget.onOrders,
          ),
        ),
      ],
    );
  }
}
