import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_realtime/zangar_realtime.dart';
import 'package:zangar_design/zangar_design.dart';

import '../admin/access.dart';
import '../admin/access_scope.dart';
import '../applications/applications_api.dart';
import '../catalog/catalog_api.dart';
import '../disputes/disputes_api.dart';
import '../orders/orders_api.dart';
import '../partners/partners_api.dart';
import '../realtime/live.dart';
import '../reviews/reviews_api.dart';
import '../support/support_api.dart';
import '../ui/access_denied_screen.dart';
import '../ui/localization/today_loc.dart';
import '../ui/strings.dart';
import '../ui/v2_blocks.dart';
import 'control_backends.dart';
import 'overview_stats.dart';
import 'overview_data.dart';
import 'overview_today.dart';
import 'overview_today_data.dart';
import '../events/events_api.dart';
import '../events/events_screen.dart';
import '../ui/settings/settings_common.dart';
import 'insights_api.dart';
import 'overview_charts.dart';
import 'overview_insights.dart';
import 'overview_kpis.dart';
import 'overview_queues.dart';

/// What the screen draws: on a phone Today is the board alone (Figma 127:245682) and the indicators are a section
/// of their own, opened from «Ещё»; a wide screen has both.
enum OverviewBlocks { all, board, indicators }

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
    this.applications,
    this.reviews,
    this.events,
    this.onCompanies,
    this.onSpecialists,
    this.onReviews,
    required this.onDisputes,
    required this.onSupport,
    this.onOrders,
    this.onProblems,
    this.quick = const [],
    this.blocks = OverviewBlocks.all,
  });

  final DisputesApi disputes;
  final SupportApi support;
  final ControlOrdersApi? orders;
  final PartnersApi? partners;
  final CatalogApi? catalog;

  /// Sources of the queues and the event list of the Today board; each block is left out without its source.
  final ApplicationsApi? applications;
  final ReviewsApi? reviews;
  final EventsApi? events;
  final VoidCallback? onCompanies;
  final VoidCallback? onSpecialists;
  final VoidCallback? onReviews;
  final VoidCallback onDisputes;
  final VoidCallback onSupport;
  final VoidCallback? onOrders;
  final VoidCallback? onProblems;
  final List<QuickAction> quick;
  final OverviewBlocks blocks;

  @override
  State<OverviewScreen> createState() => _OverviewScreenState();
}

class _OverviewScreenState extends State<OverviewScreen> {
  late OverviewData _data;
  TodayData? _today;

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

  /// Company applications are read only by an operator who may manage partners.
  ApplicationsApi? get _applications =>
      AccessScope.can(context, Perm.partnersManage) ? widget.applications : null;

  TodayData _readToday() {
    // Paged orders and specialist requests come from the tree, like on their own screens.
    final backends = ControlBackends.maybeOf(context);
    return TodayData(
      ordersPage: backends?.ordersPage,
      specialists: backends?.specialistRequests,
      applications: _applications,
      reviews: widget.reviews,
      events: widget.events,
      support: widget.support,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Permissions may arrive after the first build.
    if (_today == null || (_today!.applications == null) != (_applications == null)) _today = _readToday();
  }

  void _load() {
    _generation++;
    _insightsFuture = _insights();
    _asOf = almatyWallNow(DateTime.now());
    _data = _read();
  }

  void _reload() => setState(() {
    _load();
    _today = _readToday();
  });

  Future<void> _refreshLive() async {
    final shown = _data;
    final period = _periodIndex;
    final fresh = _read();
    final insightsRead = _insights();
    final todayRead = _readToday().settledOver(_today!);
    final next = await fresh.settledOver(shown);
    final today = await todayRead;
    final insights = await insightsRead;
    if (!mounted || next == null || !identical(shown, _data)) return;
    setState(() {
      _asOf = almatyWallNow(DateTime.now());
      _data = next;
      _today = today;
      // The period chosen meanwhile has its own read; a failed one keeps the cards as they are.
      if (period == _periodIndex && insights != null) _insightsFuture = SynchronousFuture(insights);
    });
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: zangarV31Theme(ZV31Family.work, Theme.of(context).brightness),
    child: RealtimeRefresh(topics: LiveTopics.everything, onRefresh: _refreshLive, child: Builder(builder: (_) => _dashboard())),
  );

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
                onPressed: _reload,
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
      onPressed: _reload,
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
    final events = widget.orders is EventsApi
        ? () {
            final page = SettingsChrome.around(context, EventsScreen(api: widget.orders! as EventsApi));
            Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
          }
        : null;
    return LayoutBuilder(
      builder: (context, bounds) {
        final wide = bounds.maxWidth >= 600;
        // The board shows the events link inside its event list; without that list it sits with the indicators.
        final eventsInBoard = widget.blocks != OverviewBlocks.indicators && wide && widget.events != null;
        final page = SingleChildScrollView(
          key: const Key('overview-scroll'),
          physics: widget.blocks == OverviewBlocks.board ? const AlwaysScrollableScrollPhysics() : null,
          padding: EdgeInsets.symmetric(horizontal: wide ? 24 : 20, vertical: wide ? 24 : 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.blocks != OverviewBlocks.indicators)
              TodayBoard(
                base: _data,
                today: _today!,
                onDisputes: widget.onDisputes,
                onSupport: widget.onSupport,
                onOrders: widget.onOrders,
                onProblems: widget.onProblems,
                onCompanies: widget.onCompanies,
                onSpecialists: widget.onSpecialists,
                onReviews: widget.onReviews,
                onEvents: eventsInBoard ? events : null,
              ),
              if (widget.blocks == OverviewBlocks.all) ...[
                const SizedBox(height: ZSpace.lg),
                Text(todayText(s, 'indicators'), style: ZV31Text.subtitle.copyWith(color: ZV31.of(context).ink)),
                const SizedBox(height: ZSpace.sm),
              ],
              if (widget.blocks != OverviewBlocks.board) ...[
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
                  children: [...chips, range, refresh],
                ),
              if (events != null && !eventsInBoard)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    key: const Key('open-events'),
                    onPressed: events,
                    icon: const ZV31Icon(ZV31Glyph.bell, size: 18),
                    label: Text(s['evOpen']),
                  ),
                ),
              const SizedBox(height: ZSpace.md),
              FutureBuilder<List<ControlOrder>?>(
                future: _data.orders,
                builder: (context, snapshot) => OverviewKpis(
                  ordersFuture: snapshot,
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
              if (widget.quick.isNotEmpty) ...[
                const SizedBox(height: ZSpace.md),
                QuickActions(title: s['dashQuickActions'], keyPrefix: 'overview-quick-', actions: widget.quick),
              ],
              ],
            ],
          ),
        );
        // A phone has no refresh button on Today: pull down instead.
        return widget.blocks == OverviewBlocks.board
            ? RefreshIndicator(onRefresh: () async => _reload(), child: page)
            : page;
      },
    );
  }
}
