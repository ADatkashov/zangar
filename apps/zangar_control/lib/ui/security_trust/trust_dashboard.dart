import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../security_trust/trust_api.dart';
import '../../security_trust/trust_models.dart';
import '../control_tabs.dart';
import '../kpi_tiles.dart';
import 'trust_parts.dart';
import 'trust_strings.dart';

/// Counts of the summary endpoint only; nothing is estimated on the device.
class TrustDashboard extends StatefulWidget {
  const TrustDashboard({super.key, required this.api, required this.cityName});
  final TrustApi api;
  final String Function(String slug) cityName;

  @override
  State<TrustDashboard> createState() => _TrustDashboardState();
}

class _TrustDashboardState extends State<TrustDashboard> {
  int _days = 30;
  int _version = 0;

  @override
  Widget build(BuildContext context) {
    final s = TrustStrings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.xs, ZSpace.sm, 0),
          child: Row(
            children: [
              Expanded(
                child: UnderlineTabs(
                  keyPrefix: 'trust-days-',
                  selected: '$_days',
                  items: [for (final d in const [7, 30, 90]) TabItem('$d', s.fill('period', {'n': d}))],
                  onSelect: (v) => setState(() {
                    _days = int.parse(v);
                    _version++;
                  }),
                ),
              ),
              IconButton(
                key: const Key('trust-refresh'),
                tooltip: s['refresh'],
                icon: const Icon(Icons.refresh),
                onPressed: () => setState(() => _version++),
              ),
            ],
          ),
        ),
        Expanded(
          child: TrustLoader<TrustSummary>(
            version: _version,
            load: () => widget.api.summary(_days),
            builder: (context, data, _) => _SummaryBody(data: data, cityName: widget.cityName),
          ),
        ),
      ],
    );
  }
}

class _SummaryBody extends StatelessWidget {
  const _SummaryBody({required this.data, required this.cityName});
  final TrustSummary data;
  final String Function(String slug) cityName;

  static int _sum(Iterable<KeyCount> counts) => counts.fold(0, (a, c) => a + c.count);

  @override
  Widget build(BuildContext context) {
    final s = TrustStrings.of(context);
    final z = ZangarColors.of(context);
    final cards = [
      _Breakdown(title: s['byType'], rows: [for (final c in data.byType) (s[c.key], c.count)]),
      _Breakdown(title: s['bySeverity'], rows: [for (final c in data.bySeverity) (s[c.key], c.count)]),
      _Breakdown(
        title: s['byCity'],
        rows: [for (final c in data.byCity) (c.city == null ? s['noCity'] : cityName(c.city!), c.count)],
      ),
      _Breakdown(title: s['openBySeverity'], rows: [for (final c in data.openIncidents) (s[c.key], c.count)]),
    ];
    return ListView(
      key: const Key('trust-summary'),
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        KpiGrid(
          tiles: [
            KpiTile(label: s['kTotal'], value: '${data.totalEvents}', icon: Icons.list_alt_outlined, tint: z.primary),
            KpiTile(
              label: s['kHigh'],
              value: '${_sum(data.bySeverity.where((c) => c.key == 'HIGH'))}',
              icon: Icons.priority_high,
              tint: z.danger,
            ),
            KpiTile(label: s['kIncidents'], value: '${_sum(data.openIncidents)}', icon: Icons.emergency_outlined, tint: z.pending.fg),
            KpiTile(label: s['kCases'], value: '${data.openFraudCases}', icon: Icons.policy_outlined, tint: z.primary),
          ],
        ),
        const SizedBox(height: ZSpace.md),
        _Series(data: data),
        const SizedBox(height: ZSpace.md),
        LayoutBuilder(
          builder: (context, box) {
            final columns = box.maxWidth >= 760 ? 2 : 1;
            final width = (box.maxWidth - ZSpace.md * (columns - 1)) / columns;
            return Wrap(
              spacing: ZSpace.md,
              runSpacing: ZSpace.md,
              children: [for (final card in cards) SizedBox(width: width, child: card)],
            );
          },
        ),
      ],
    );
  }
}

/// One bar per day, zeros included, as the server returns them.
class _Series extends StatelessWidget {
  const _Series({required this.data});
  final TrustSummary data;

  @override
  Widget build(BuildContext context) {
    final s = TrustStrings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final top = data.series.fold(0, (a, d) => math.max(a, d.count));
    return ZCard(
      key: const Key('trust-series'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s['series'], style: t.titleSmall),
          Text(s.fill('range', {'from': data.from, 'to': data.to}), style: t.bodySmall?.copyWith(color: z.muted)),
          const SizedBox(height: ZSpace.sm),
          if (top == 0)
            Text(s['noData'], style: t.bodyMedium?.copyWith(color: z.muted))
          else
            Semantics(
              label: '${s['series']}: ${data.totalEvents}',
              child: SizedBox(
                height: 96,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final day in data.series)
                      Expanded(
                        child: Tooltip(
                          message: '${day.date}: ${day.count}',
                          child: Container(
                            height: day.count == 0 ? 2 : 8 + 88 * day.count / top,
                            margin: const EdgeInsets.symmetric(horizontal: 1),
                            decoration: BoxDecoration(
                              color: day.count == 0 ? z.outline : z.primary,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Breakdown extends StatelessWidget {
  const _Breakdown({required this.title, required this.rows});
  final String title;
  final List<(String, int)> rows;

  @override
  Widget build(BuildContext context) {
    final s = TrustStrings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final top = rows.fold(0, (a, r) => math.max(a, r.$2));
    return ZCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: t.titleSmall),
          if (rows.isEmpty) Text(s['noData'], style: t.bodyMedium?.copyWith(color: z.muted)),
          for (final (label, count) in rows) ...[
            const SizedBox(height: ZSpace.sm),
            Row(
              children: [
                Expanded(child: Text(label, style: t.bodyMedium)),
                const SizedBox(width: ZSpace.sm),
                Text('$count', style: t.titleSmall),
              ],
            ),
            const SizedBox(height: ZSpace.xs),
            LinearProgressIndicator(value: top == 0 ? 0 : count / top, minHeight: 4, backgroundColor: z.skeleton),
          ],
        ],
      ),
    );
  }
}
