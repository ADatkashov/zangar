import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../marketing/marketing_center_api.dart';
import '../finance_v31_table.dart' show V31FilterMenu;
import '../localization/loc.dart';
import '../v31_tabs.dart' show v31PhoneWidth;
import '../wired/failure.dart';
import 'dashboard_chart.dart';
import 'marketing_format.dart';

/// Marketing overview (slot 081, Figma 127:249481, phone 9615:422269). All figures are the server's; metrics it cannot
/// compute are listed with its reason.
class MarketingDashboardView extends StatefulWidget {
  const MarketingDashboardView({super.key, required this.api, this.actions = const [], this.revision = 0});
  final MarketingCenterApi api;

  /// Changed by the owner to read the figures again, keeping the chosen period and metric.
  final int revision;

  /// Section actions shown beside the period filter.
  final List<Widget> actions;

  @override
  State<MarketingDashboardView> createState() => _MarketingDashboardViewState();
}

class _MarketingDashboardViewState extends State<MarketingDashboardView> {
  MarketingDashboard? _data;
  Object? _error;
  bool _loading = true;
  String _metric = 'clicks';

  /// Days of a chosen period; null is the server's default of 30.
  int? _days;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(MarketingDashboardView old) {
    super.didUpdateWidget(old);
    if (old.revision != widget.revision) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final days = _days;
      final now = DateTime.now();
      final d = days == null
          ? await widget.api.dashboard()
          : await widget.api.dashboard(from: now.subtract(Duration(days: days)), to: now);
      if (!mounted) return;
      setState(() {
        _data = d;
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

  /// A bordered card; a [Material], so that the chips inside paint their pills on it.
  Widget _card(Key? key, List<Widget> children) {
    final z = ZV31.of(context);
    return Padding(
      key: key,
      padding: const EdgeInsets.only(bottom: 16),
      child: Material(
        color: z.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(z.radiusCard),
          side: BorderSide(color: z.divider),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
        ),
      ),
    );
  }

  Widget _section(Key key, String title, List<Widget> children) => Column(
    key: key,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(title, style: ZV31Text.bodyStrong.copyWith(color: ZV31.of(context).ink)),
      const SizedBox(height: 12),
      ...children,
      const SizedBox(height: 12),
    ],
  );

  Widget _tile(({String key, String label, String value, String? delta}) k) {
    final z = ZV31.of(context);
    return Container(
      key: Key(k.key),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: z.surface,
        borderRadius: BorderRadius.circular(z.radiusCard),
        border: Border.all(color: z.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(k.label, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
          const SizedBox(height: 4),
          Text(k.value, style: ZV31Text.title.copyWith(color: z.ink, fontSize: 30, letterSpacing: -0.75)),
          if (k.delta != null) Text(k.delta!, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
        ],
      ),
    );
  }

  Widget _kpis(List<({String key, String label, String value, String? delta})> items, double width) {
    if (width < v31PhoneWidth) {
      return Column(
        children: [
          for (final k in items)
            KeyedSubtree(
              key: Key(k.key),
              child: ZV31ListRow(title: k.label, subtitle: k.delta, trailing: k.value, showChevron: false),
            ),
          const SizedBox(height: 16),
        ],
      );
    }
    if (width >= 900) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [for (final k in items) Expanded(child: _tile(k))],
          ),
        ),
      );
    }
    const perRow = 3;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: LayoutBuilder(
        builder: (context, box) {
          final w = (box.maxWidth - 12 * (perRow - 1)) / perRow;
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [for (final k in items) SizedBox(width: w, child: _tile(k))],
          );
        },
      ),
    );
  }

  Widget _toolbar(Loc l, bool phone) => Padding(
    padding: EdgeInsets.only(bottom: phone ? 4 : 12),
    child: Row(
      children: [
        Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: V31FilterMenu(
              prefix: 'mc-period',
              label: l['prPeriod'],
              options: [(null, l['mcPeriod30']), ('7', l['mcPeriod7']), ('90', l['mcPeriod90'])],
              selected: _days?.toString(),
              onSelected: (v) {
                _days = v == null ? null : int.parse(v);
                _load();
              },
            ),
          ),
        ),
        ...widget.actions,
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) => _content(context, box.maxWidth));

  Widget _content(BuildContext context, double width) {
    final l = Loc.of(context);
    final z = ZV31.of(context);
    final phone = width < v31PhoneWidth;
    final pad = phone ? 16.0 : 24.0;
    final d = _data;
    if (_loading && d == null) {
      return ListView(padding: EdgeInsets.all(pad), children: [ZV31Skeleton(label: l['mcDashTitle'])]);
    }
    if (_error != null && d == null) {
      return ZErrorState(key: const Key('mc-error'), title: l['mcLoadFailed'], message: failureText(l, _error!), retryLabel: l['retry'], onRetry: _load);
    }
    final x = d!;
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    final body = ZV31Text.body.copyWith(color: z.ink);
    final conv = x.conversionBps == null || x.previousConversionBps == null
        ? null
        : '${((x.conversionBps! - x.previousConversionBps!) / 100).toStringAsFixed(1)} ${l['mcPoints']}';
    final series = [for (final p in x.series) switch (_metric) { 'impressions' => p.impressions, 'clicks' => p.clicks, _ => p.orders }];
    final totalSources = x.sources.values.fold<int>(0, (a, b) => a + b);
    final metrics = [('impressions', l['mcImpressions']), ('clicks', l['mcClicks']), ('orders', l['mcOrders'])];
    final kpis = [
      (key: 'mc-kpi-impressions', label: l['mcImpressions'], value: spaced(x.impressions.value), delta: deltaPercent(x.impressions.value, x.impressions.previous)),
      (key: 'mc-kpi-clicks', label: l['mcClicks'], value: spaced(x.clicks.value), delta: deltaPercent(x.clicks.value, x.clicks.previous)),
      (key: 'mc-kpi-orders', label: l['mcOrders'], value: spaced(x.marketingOrders.value), delta: deltaPercent(x.marketingOrders.value, x.marketingOrders.previous)),
      (key: 'mc-kpi-promo', label: l['mcPromoUses'], value: spaced(x.promoUses.value), delta: deltaPercent(x.promoUses.value, x.promoUses.previous)),
      (key: 'mc-kpi-conv', label: l['mcConversion'], value: x.conversionBps == null ? '—' : bps(x.conversionBps!), delta: conv),
    ];
    final chart = _card(const Key('mc-chart'), [
      Text(l['mcChartOf'].replaceAll('{metric}', metrics.firstWhere((m) => m.$1 == _metric).$2.toLowerCase()), style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
      const SizedBox(height: 4),
      Wrap(spacing: 8, children: [
        for (final (k, label) in metrics)
          ZV31Chip(key: Key('mc-metric-$k'), label: label, selected: _metric == k, onTap: () => setState(() => _metric = k)),
      ]),
      const SizedBox(height: 12),
      if (series.every((v) => v == 0))
        SizedBox(height: 80, child: Center(child: Text(l['mcSeriesEmpty'], key: const Key('mc-series-empty'), style: muted)))
      else
        DashboardChart(days: [for (final p in x.series) p.day], values: series),
    ]);
    final activities = _card(const Key('mc-activities'), [
      _section(const Key('mc-activities-list'), l['mcActivities'], [
      if (x.activities.isEmpty) Text(l['mcActivitiesEmpty'], key: const Key('mc-activities-empty'), style: muted),
      for (final a in x.activities)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Text('${dateTime(a.at)} · ${codeLabel(l, 'mcType', a.type)} · ${a.title} · ${codeLabel(l, 'mcSt', a.result)}', style: muted),
        ),
      ]),
    ]);
    final sources = _section(const Key('mc-sources'), l['mcSources'], [
      if (totalSources == 0) Text(l['mcSourcesEmpty'], key: const Key('mc-sources-empty'), style: muted),
      for (final e in x.sources.entries)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            Expanded(child: Text(codeLabel(l, 'mcSrc', e.key), style: body.copyWith(color: z.inkMuted))),
            const SizedBox(width: 8),
            Text('${spaced(e.value)}${totalSources == 0 ? '' : ' · ${(e.value * 100 / totalSources).toStringAsFixed(1)}%'}', key: Key('mc-src-${e.key}'), style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
          ]),
        ),
    ]);
    final banners = _section(const Key('mc-banners'), '${l['mcBanners']} · ${l['mcThCtr']}', [
      if (x.banners.isEmpty) Text(l['mcBannersEmpty'], key: const Key('mc-banners-empty'), style: muted),
      for (final b in x.banners)
        Padding(
          key: Key('mc-banner-${b.id}'),
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(b.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: body.copyWith(color: z.inkMuted)),
                  Text('${l['mcThImpressions']}: ${spaced(b.impressions)} · ${l['mcThClicks']}: ${spaced(b.clicks)}', style: muted),
                ]),
              ),
              const SizedBox(width: 8),
              Text(b.ctrBps == null ? '—' : bps(b.ctrBps!), style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
            ],
          ),
        ),
    ]);
    final unavailable = x.unavailable.isEmpty
        ? null
        : Padding(
            key: const Key('mc-unavailable'),
            padding: EdgeInsets.zero,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('${l['mcUnavailable']}: ${l['mcUnavailableNote']}', style: muted),
              for (final u in x.unavailable) Text('${u.metric}: ${u.reason}', style: muted),
            ]),
          );
    final facts = _card(null, [sources, banners, ?unavailable]);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        key: const Key('mc-dash-scroll'),
        padding: EdgeInsets.fromLTRB(pad, 8, pad, 8),
        children: [
          _toolbar(l, phone),
          _kpis(kpis, width),
          if (width >= 900)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: Column(children: [chart, activities])),
                const SizedBox(width: 16),
                SizedBox(width: 420, child: facts),
              ],
            )
          else ...[chart, facts, activities],
        ],
      ),
    );
  }
}
