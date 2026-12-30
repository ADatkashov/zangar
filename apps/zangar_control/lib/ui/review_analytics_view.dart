import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:zangar_realtime/zangar_realtime.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../reviews/review_insights_api.dart';
import 'localization/wire_strings.dart';
import 'paged_view.dart' show LoadFailure;
import 'review_range_button.dart';
import 'review_timeline_chart.dart';
import '../realtime/live.dart';

/// Rating analytics over published reviews (slot 080). Not in the contract and not drawn: the city and category pickers of the
/// reference (the API accepts them but no dictionary is wired here), the "by order result" donut (only the share of orders with a
/// dispute exists) and per-day review volume beyond the server buckets.
class ReviewAnalyticsView extends StatefulWidget {
  const ReviewAnalyticsView({super.key, required this.api});
  final ReviewInsightsApi api;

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

  Widget _tile(String key, String label, String value, {String? sub}) =>
      Container(
        key: Key(key),
        width: 190,
        padding: const EdgeInsets.all(ZSpace.sm),
        decoration: BoxDecoration(
          border: Border.all(
            color: ZangarColors.of(context).muted.withValues(alpha: 0.25),
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: ZangarColors.of(context).muted),
            ),
            Text(
              value,
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            if (sub != null)
              Text(sub, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      );

  Widget _card(String title, Widget child, {Key? key}) => Padding(
    padding: const EdgeInsets.only(bottom: ZSpace.md),
    child: ZCard(
      key: key,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: ZSpace.sm),
          child,
        ],
      ),
    ),
  );

  Widget _body(RatingAnalytics a, WireStrings w) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final delta = a.delta;
    final maxCount = a.distribution.fold<int>(
      1,
      (m, d) => d.count > m ? d.count : m,
    );
    String cat(
      ({
        String? id,
        String? titleRu,
        String? titleKk,
        String? titleEn,
        double? average,
        int reviews,
        double? delta,
      })
      c,
    ) =>
        (switch (w.lang) {
              'kk' => c.titleKk,
              'en' => c.titleEn,
              _ => c.titleRu,
            } ??
            c.titleRu) ??
        w['raNoCategory'];
    return SingleChildScrollView(
      key: const Key('ra-body'),
      padding: const EdgeInsets.all(ZSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: ZSpace.sm,
            runSpacing: ZSpace.sm,
            children: [
              _tile(
                'ra-average',
                w['raAverage'],
                a.average == null ? '—' : a.average!.toStringAsFixed(2),
                sub: delta == null
                    ? w['raNoDelta']
                    : '${delta >= 0 ? '+' : ''}${delta.toStringAsFixed(2)}',
              ),
              _tile(
                'ra-total',
                w['raTotal'],
                '${a.total}',
                sub: '${w['raWithDispute']}: ${a.withDispute}',
              ),
              _tile(
                'ra-positive',
                w['raPositive'],
                '${a.positive}',
                sub: _pct(a.positive, a.total),
              ),
              _tile(
                'ra-neutral',
                w['raNeutral'],
                '${a.neutral}',
                sub: _pct(a.neutral, a.total),
              ),
              _tile(
                'ra-negative',
                w['raNegative'],
                '${a.negative}',
                sub: _pct(a.negative, a.total),
              ),
            ],
          ),
          const SizedBox(height: ZSpace.md),
          _card(
            w['raDistribution'],
            Column(
              children: [
                for (final d in a.distribution.reversed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        SizedBox(width: 36, child: Text('${d.stars} ★')),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              minHeight: 10,
                              value: d.count / maxCount,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 90,
                          child: Text(
                            '${_pct(d.count, a.total)}  ${d.count}',
                            textAlign: TextAlign.end,
                            style: t.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            key: const Key('ra-distribution'),
          ),
          _card(
            '${w['raTimeline']} (${w.wire('raBucket', a.bucket)})',
            a.timeline.isEmpty
                ? Text(
                    w['raEmpty'],
                    style: t.bodySmall?.copyWith(color: z.muted),
                  )
                : ReviewTimelineChart(points: a.timeline),
            key: const Key('ra-timeline'),
          ),
          _card(
            w['raTop'],
            a.topSpecialists.isEmpty
                ? Text(
                    w['raTopEmpty'],
                    key: const Key('ra-top-empty'),
                    style: t.bodySmall?.copyWith(color: z.muted),
                  )
                : Column(
                    children: [
                      for (final (i, s) in a.topSpecialists.indexed)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            radius: 14,
                            child: Text('${i + 1}'),
                          ),
                          title: Text(s.name),
                          subtitle: s.specialty == null
                              ? null
                              : Text(s.specialty!),
                          trailing: Text(
                            '${s.average?.toStringAsFixed(2) ?? '—'} (${s.reviews})',
                          ),
                        ),
                    ],
                  ),
            key: const Key('ra-top'),
          ),
          _card(
            w['raCategories'],
            a.categories.isEmpty
                ? Text(
                    w['raEmpty'],
                    style: t.bodySmall?.copyWith(color: z.muted),
                  )
                : Column(
                    children: [
                      for (final c in a.categories)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(cat(c)),
                          subtitle: Text('${w['raReviews']}: ${c.reviews}'),
                          trailing: Text(
                            '${c.average?.toStringAsFixed(2) ?? '—'}${c.delta == null ? '' : '  ${c.delta! >= 0 ? '+' : ''}${c.delta!.toStringAsFixed(2)}'}',
                          ),
                        ),
                    ],
                  ),
            key: const Key('ra-categories'),
          ),
          _card(
            w['raModeration'],
            Wrap(
              spacing: ZSpace.sm,
              runSpacing: ZSpace.sm,
              children: [
                _tile(
                  'ra-published',
                  w['raPublished'],
                  '${a.moderation.published}',
                ),
                _tile('ra-hidden', w['raHidden'], '${a.moderation.hidden}'),
                _tile('ra-pending', w['raPending'], '${a.moderation.pending}'),
              ],
            ),
          ),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: ZSpace.md),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _range == null
                      ? w['raDefaultPeriod']
                      : '${wireDate(_range!.start)} – ${wireDate(_range!.end)}',
                  key: const Key('ra-period'),
                ),
              ),
              ReviewRangeButton(
                range: _range,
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
        ),
        Expanded(
          child: FutureBuilder<RatingAnalytics>(
            future: _load,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return ListView(
                  padding: const EdgeInsets.all(ZSpace.md),
                  children: [
                    for (var i = 0; i < 3; i++)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 10),
                        child: ZSkeleton(height: 90),
                      ),
                  ],
                );
              }
              if (snap.hasError) {
                return LoadFailure(error: snap.error!, onRetry: _reload);
              }
              return _body(snap.requireData, w);
            },
          ),
        ),
      ],
    );
  }
}
