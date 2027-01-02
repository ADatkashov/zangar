import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:zangar_realtime/zangar_realtime.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../reviews/review_insights_api.dart';
import 'localization/moderation_v31_loc.dart';
import 'localization/wire_strings.dart';
import 'paged_view.dart' show LoadFailure;
import 'review_range_button.dart';
import 'review_timeline_chart.dart';
import 'review_v31_parts.dart';
import 'strings.dart';
import '../realtime/live.dart';

/// Rating analytics over published reviews (frame 127:249337). Not in the contract and not drawn: the city and category pickers of the
/// reference (the API accepts them but no dictionary is wired here), the "by order result" donut (only the share of orders with a
/// dispute exists) and per-day review volume beyond the server buckets.
class ReviewAnalyticsView extends StatefulWidget {
  const ReviewAnalyticsView({super.key, required this.api, this.tabs = const []});
  final ReviewInsightsApi api;

  /// The section tabs, drawn on the left of the period row.
  final List<Widget> tabs;

  @override
  State<ReviewAnalyticsView> createState() => _ReviewAnalyticsViewState();
}

class _ReviewAnalyticsViewState extends State<ReviewAnalyticsView> {
  DateTimeRange? _range;
  late Future<RatingAnalytics> _load = _fetch();

  Future<RatingAnalytics> _fetch() => widget.api.analytics(
    from: reviewRangeFrom(_range),
    to: reviewRangeTo(_range),
  );

  void _reload() => setState(() { _load = _fetch(); });

  String _pct(int part, int total) =>
      total == 0 ? '—' : '${(part * 100 / total).toStringAsFixed(1)}%';

  Widget _tile(String key, String label, String value, {String? sub, Color? color}) {
    final c = v31Of(context);
    return V31Pane(
      key: Key(key),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: ZV31Text.caption.copyWith(color: c.inkMuted)),
          Text(value, style: ZV31Text.headline.copyWith(color: color ?? c.ink)),
          if (sub != null) Text(sub, style: ZV31Text.caption.copyWith(color: c.inkMuted)),
        ],
      ),
    );
  }

  Widget _card(String title, List<Widget> children, {Key? key}) => V31Pane(
    key: key,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        V31Heading(title),
        const SizedBox(height: ZSpace.xs),
        ...children,
      ],
    ),
  );

  Widget _bars(RatingAnalytics a) {
    final c = v31Of(context);
    final max = a.distribution.fold<int>(1, (m, d) => d.count > m ? d.count : m);
    final caption = ZV31Text.caption.copyWith(color: c.inkMuted);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final d in a.distribution.reversed)
          Expanded(
            child: Semantics(
              label: '${d.stars} ★: ${d.count}, ${_pct(d.count, a.total)}',
              excludeSemantics: true,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('${d.count}', style: caption),
                  const SizedBox(height: 4),
                  Container(
                    width: 28,
                    height: 10 + 186 * d.count / max,
                    decoration: BoxDecoration(color: c.primary, borderRadius: BorderRadius.circular(c.radiusControl)),
                  ),
                  const SizedBox(height: 4),
                  Text('${d.stars}', style: caption),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _body(RatingAnalytics a, WireStrings w, bool wide) {
    final l = ModStrings.of(context);
    final c = v31Of(context);
    final muted = ZV31Text.caption.copyWith(color: c.inkMuted);
    final delta = a.delta;
    String cat(
      ({String? id, String? titleRu, String? titleKk, String? titleEn, double? average, int reviews, double? delta}) c,
    ) =>
        (switch (w.lang) {
              'kk' => c.titleKk,
              'en' => c.titleEn,
              _ => c.titleRu,
            } ??
            c.titleRu) ??
        w['raNoCategory'];
    final tiles = [
      _tile('ra-total', l['kpiTotal'], '${a.total}', sub: '${w['raWithDispute']}: ${a.withDispute}'),
      _tile(
        'ra-average',
        l['kpiAverage'],
        a.average == null ? '—' : a.average!.toStringAsFixed(2),
        sub: delta == null ? w['raNoDelta'] : '${delta >= 0 ? '+' : ''}${delta.toStringAsFixed(2)}',
      ),
      _tile('ra-published', l['kpiPublished'], '${a.moderation.published}'),
      _tile('ra-hidden', l['kpiHidden'], '${a.moderation.hidden} / ${a.moderation.pending}', color: c.warningFg),
    ];
    final charts = [
      _card(w['raDistribution'], [_bars(a)], key: const Key('ra-distribution')),
      const SizedBox(height: ZSpace.md),
      _card(
        '${w['raTimeline']} (${w.wire('raBucket', a.bucket)})',
        [if (a.timeline.isEmpty) Text(w['raEmpty'], style: muted) else ReviewTimelineChart(points: a.timeline)],
        key: const Key('ra-timeline'),
      ),
    ];
    final side = _card(l['categories'], [
      Column(
        key: const Key('ra-categories'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (a.categories.isEmpty) Text(w['raEmpty'], style: muted),
          for (final row in a.categories)
            V31Line(
              cat(row),
              '${row.average?.toStringAsFixed(2) ?? '—'} (${row.reviews})${row.delta == null ? '' : '  ${row.delta! >= 0 ? '+' : ''}${row.delta!.toStringAsFixed(2)}'}',
            ),
        ],
      ),
      V31Heading(l['sentiment']),
      for (final (key, label, value) in [
        ('ra-positive', 'rvPositive', a.positive),
        ('ra-neutral', 'rvNeutral', a.neutral),
        ('ra-negative', 'rvNegative', a.negative),
      ])
        KeyedSubtree(key: Key(key), child: V31Line(Strings.of(context)[label], '$value · ${_pct(value, a.total)}')),
      V31Heading(l['top']),
      Column(
        key: const Key('ra-top'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (a.topSpecialists.isEmpty) Text(w['raTopEmpty'], key: const Key('ra-top-empty'), style: muted),
          for (final s in a.topSpecialists) ...[
            V31Line(s.name, '${s.average?.toStringAsFixed(2) ?? '—'} (${s.reviews})'),
            if (s.specialty != null) Text(s.specialty!, style: muted),
          ],
        ],
      ),
    ]);
    return SingleChildScrollView(
      key: const Key('ra-body'),
      padding: EdgeInsets.fromLTRB(wide ? ZSpace.lg : ZSpace.md, ZSpace.xs, wide ? ZSpace.lg : ZSpace.md, ZSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < tiles.length; i += wide ? 4 : 2) ...[
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (j, tile) in tiles.skip(i).take(wide ? 4 : 2).indexed) ...[
                    if (j > 0) const SizedBox(width: ZSpace.sm),
                    Expanded(child: tile),
                  ],
                ],
              ),
            ),
            const SizedBox(height: ZSpace.md),
          ],
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: charts)),
                const SizedBox(width: ZSpace.md),
                SizedBox(width: 360, child: side),
              ],
            )
          else ...[
            ...charts,
            const SizedBox(height: ZSpace.md),
            side,
          ],
        ],
      ),
    );
  }

  Future<void> _refreshLive() {
    final range = _range;
    return silently(_fetch, (value) {
      if (mounted && range == _range) setState(() { _load = SynchronousFuture(value); });
    });
  }

  @override
  Widget build(BuildContext context) =>
      RealtimeRefresh(topics: LiveTopics.reviews, onRefresh: _refreshLive, child: _screen(context));

  Widget _screen(BuildContext context) {
    final w = WireStrings.of(context);
    final side = MediaQuery.sizeOf(context).width < 600 ? ZSpace.md : ZSpace.lg;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(side, ZSpace.md, side, 0),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: ZSpace.md,
            children: [
              Wrap(spacing: ZSpace.xs, children: widget.tabs),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: ZSpace.xs,
                children: [
                  ReviewRangeButton(
                    range: _range,
                    chipLabel: w['raDefaultPeriod'],
                    labelKey: const Key('ra-period'),
                    onChanged: (r) {
                      _range = r;
                      _reload();
                    },
                  ),
                  IconButton(
                    key: const Key('ra-refresh'),
                    tooltip: w['refresh'],
                    onPressed: _reload,
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) => FutureBuilder<RatingAnalytics>(
              future: _load,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return ListView(
                    padding: const EdgeInsets.all(ZSpace.md),
                    children: [
                      for (var i = 0; i < 3; i++)
                        const Padding(padding: EdgeInsets.only(bottom: 10), child: ZSkeleton(height: 90)),
                    ],
                  );
                }
                if (snap.hasError) return LoadFailure(error: snap.error!, onRetry: _reload);
                return _body(snap.requireData, w, v31Wide(context, box));
              },
            ),
          ),
        ),
      ],
    );
  }
}
