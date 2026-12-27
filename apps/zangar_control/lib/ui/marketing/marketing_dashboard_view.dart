import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../marketing/marketing_center_api.dart';
import '../localization/loc.dart';
import '../section_layout.dart';
import '../wired/failure.dart';
import 'marketing_format.dart';
import '../control_palette.dart';

class _BarsPainter extends CustomPainter {
  _BarsPainter(this.values, this.color);
  final List<int> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final max = values.reduce((a, b) => a > b ? a : b);
    final w = size.width / values.length;
    final paint = Paint()..color = color;
    for (var i = 0; i < values.length; i++) {
      final h = max == 0 ? 0.0 : size.height * values[i] / max;
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(i * w + w * 0.15, size.height - h, w * 0.7, h), const Radius.circular(2)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) => old.values != values || old.color != color;
}

/// Marketing dashboard (slot 081). All figures are the server's; metrics it cannot compute are listed with its reason.
class MarketingDashboardView extends StatefulWidget {
  const MarketingDashboardView({super.key, required this.api});
  final MarketingCenterApi api;

  @override
  State<MarketingDashboardView> createState() => _MarketingDashboardViewState();
}

class _MarketingDashboardViewState extends State<MarketingDashboardView> {
  MarketingDashboard? _data;
  Object? _error;
  bool _loading = true;
  String _metric = 'orders';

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
      final d = await widget.api.dashboard();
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

  Widget _kpi(String key, String label, String value, IconData icon, String? delta, Loc l) =>
      zKpiTile(context, key, label, value, icon, controlViolet, note: delta);

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final d = _data;
    if (_loading && d == null) {
      return ListView(padding: const EdgeInsets.all(ZSpace.md), children: [for (var i = 0; i < 3; i++) const Padding(padding: EdgeInsets.only(bottom: ZSpace.md), child: ZSkeleton(height: 80))]);
    }
    if (_error != null && d == null) {
      return ZErrorState(key: const Key('mc-error'), title: l['mcLoadFailed'], message: failureText(l, _error!), retryLabel: l['retry'], onRetry: _load);
    }
    final x = d!;
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final conv = x.conversionBps == null
        ? null
        : (x.previousConversionBps == null ? null : '${((x.conversionBps! - x.previousConversionBps!) / 100).toStringAsFixed(1)} ${l['mcPoints']}');
    final series = [for (final p in x.series) switch (_metric) { 'impressions' => p.impressions, 'clicks' => p.clicks, _ => p.orders }];
    final totalSources = x.sources.values.fold<int>(0, (a, b) => a + b);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        key: const Key('mc-dash-scroll'),
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          Text(l['mcDashTitle'], style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          Text(l['mcPeriod30'], style: t.bodySmall?.copyWith(color: z.muted)),
          const SizedBox(height: ZSpace.sm),
          KpiStrip(children: [
            _kpi('mc-kpi-impressions', l['mcImpressions'], spaced(x.impressions.value), Icons.campaign_outlined, deltaPercent(x.impressions.value, x.impressions.previous), l),
            _kpi('mc-kpi-clicks', l['mcClicks'], spaced(x.clicks.value), Icons.ads_click, deltaPercent(x.clicks.value, x.clicks.previous), l),
            _kpi('mc-kpi-orders', l['mcOrders'], spaced(x.marketingOrders.value), Icons.shopping_bag_outlined, deltaPercent(x.marketingOrders.value, x.marketingOrders.previous), l),
            _kpi('mc-kpi-promo', l['mcPromoUses'], spaced(x.promoUses.value), Icons.percent, deltaPercent(x.promoUses.value, x.promoUses.previous), l),
            _kpi('mc-kpi-conv', l['mcConversion'], x.conversionBps == null ? '—' : bps(x.conversionBps!), Icons.layers_outlined, conv, l),
          ]),
          const SizedBox(height: ZSpace.md),
          ZCard(
            key: const Key('mc-chart'),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(l['mcChart'], style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: ZSpace.xs),
              Wrap(spacing: ZSpace.xs, children: [
                for (final (k, label) in [('impressions', l['mcImpressions']), ('clicks', l['mcClicks']), ('orders', l['mcOrders'])])
                  ChoiceChip(key: Key('mc-metric-$k'), label: Text(label), selected: _metric == k, onSelected: (_) => setState(() => _metric = k)),
              ]),
              const SizedBox(height: ZSpace.sm),
              if (series.every((v) => v == 0))
                SizedBox(height: 80, child: Center(child: Text(l['mcSeriesEmpty'], key: const Key('mc-series-empty'))))
              else
                SizedBox(height: 140, child: CustomPaint(painter: _BarsPainter(series, controlViolet))),
            ]),
          ),
          const SizedBox(height: ZSpace.md),
          ZCard(
            key: const Key('mc-sources'),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(l['mcSources'], style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: ZSpace.xs),
              if (totalSources == 0) Text(l['mcSourcesEmpty'], key: const Key('mc-sources-empty')),
              for (final e in x.sources.entries)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(children: [
                    Expanded(child: Text(codeLabel(l, 'mcSrc', e.key))),
                    Text('${spaced(e.value)}${totalSources == 0 ? '' : ' · ${(e.value * 100 / totalSources).toStringAsFixed(1)}%'}', key: Key('mc-src-${e.key}')),
                  ]),
                ),
            ]),
          ),
          const SizedBox(height: ZSpace.md),
          ZCard(
            key: const Key('mc-banners'),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(l['mcBanners'], style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: ZSpace.xs),
              if (x.banners.isEmpty) Text(l['mcBannersEmpty'], key: const Key('mc-banners-empty')),
              for (final b in x.banners)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text(b.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                    Text('${l['mcThImpressions']}: ${spaced(b.impressions)} · ${l['mcThClicks']}: ${spaced(b.clicks)} · ${l['mcThCtr']}: ${b.ctrBps == null ? '—' : bps(b.ctrBps!)}', key: Key('mc-banner-${b.id}'), style: t.bodySmall),
                  ]),
                ),
            ]),
          ),
          const SizedBox(height: ZSpace.md),
          ZCard(
            key: const Key('mc-activities'),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(l['mcActivities'], style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: ZSpace.xs),
              if (x.activities.isEmpty) Text(l['mcActivitiesEmpty'], key: const Key('mc-activities-empty')),
              for (final a in x.activities)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Text('${dateTime(a.at)} · ${codeLabel(l, 'mcType', a.type)} · ${a.title} · ${codeLabel(l, 'mcSt', a.result)}', style: t.bodySmall),
                ),
            ]),
          ),
          if (x.unavailable.isNotEmpty) ...[
            const SizedBox(height: ZSpace.md),
            ZCard(
              key: const Key('mc-unavailable'),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(l['mcUnavailable'], style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                Text(l['mcUnavailableNote'], style: t.bodySmall?.copyWith(color: z.muted)),
                const SizedBox(height: ZSpace.xs),
                for (final u in x.unavailable) Text('${u.metric}: ${u.reason}', style: t.bodySmall),
              ]),
            ),
          ],
        ],
      ),
    );
  }
}
