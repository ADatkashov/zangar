import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../analytics/analytics_reports_api.dart';
import '../amount_format.dart';
import '../finance_v31.dart';
import '../people_v31.dart' show PCard;
import '../strings.dart';
import 'analytics_charts.dart';

/// Period presets shared by the retention and report tabs (real server filter, never a fake range).
const anaPeriodDays = [7, 30, 90];

Widget anaPeriodChips(BuildContext context, Strings s, int days, ValueChanged<int> onChanged) => V31Surface(
  child: Wrap(
    spacing: 8,
    children: [
      for (final d in anaPeriodDays)
        KeyedSubtree(
          key: Key('ana-period-$d'),
          child: V31Chip(label: s['anaPeriod$d'], selected: days == d, onTap: () => onChanged(d)),
        ),
    ],
  ),
);

/// Share in basis points as a percent; null stays an honest dash.
String anaBps(num? bps, {String separator = '.'}) => bps == null ? '—' : '${(bps / 100).toStringAsFixed(1).replaceAll('.0', '').replaceAll('.', separator)}%';

int? _int(Object? v) => v is num ? v.toInt() : null;

/// Conversion and retention (slot 095) from `GET /control/analytics/retention`.
class AnalyticsRetentionTab extends StatefulWidget {
  const AnalyticsRetentionTab({super.key, required this.api});
  final AnalyticsReportsApi api;

  @override
  State<AnalyticsRetentionTab> createState() => _AnalyticsRetentionTabState();
}

class _AnalyticsRetentionTabState extends State<AnalyticsRetentionTab> {
  int _days = 30;
  late Future<Map<String, dynamic>> _future = _load();

  Future<Map<String, dynamic>> _load() {
    final to = DateTime.now();
    return widget.api.retention(
      from: to.subtract(Duration(days: _days)),
      to: to,
    );
  }

  Widget _period(Strings s) => PopupMenuButton<int>(
    key: const Key('ana-ret-period'),
    tooltip: s['anaRetPeriod'],
    onSelected: (d) => setState(() {
      _days = d;
      _future = _load();
    }),
    itemBuilder: (_) => [for (final d in anaPeriodDays) PopupMenuItem(key: Key('ana-period-$d'), value: d, child: Text(s['anaPeriod$d']))],
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Builder(
        builder: (context) {
          final colors = Theme.of(context).colorScheme;
          return Container(
            constraints: const BoxConstraints(minHeight: 36),
            padding: const EdgeInsets.fromLTRB(12, 6, 10, 6),
            decoration: BoxDecoration(
              border: Border.all(color: colors.outline),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(child: Text('${s['anaRetPeriod']}: ${s['anaPeriod$_days']}', style: Theme.of(context).textTheme.labelLarge)),
                const SizedBox(width: 8),
                const Icon(Icons.expand_more, size: 16),
              ],
            ),
          );
        },
      ),
    ),
  );

  /// `2026-09` or `2026-09-01` reads as the month's name; anything else is shown as sent.
  String _month(BuildContext context, Object? cohort) {
    final text = '$cohort';
    final date = RegExp(r'^\d{4}-\d{2}(-\d{2})?$').hasMatch(text) ? DateTime.tryParse(text.length == 7 ? '$text-01' : text) : null;
    if (date == null) return text;
    // The server sends the last six cohorts, so the month alone names each (frame 127:251053).
    final month = MaterialLocalizations.of(context).formatMonthYear(date).split(' ').first;
    return month.isEmpty ? text : '${month[0].toUpperCase()}${month.substring(1)}';
  }

  Widget _cohortTable(BuildContext context, Strings s, List<Map<String, dynamic>> cohorts) {
    // Calendar months as drawn; a server without them still answers by days since the first order.
    final byMonth = cohorts.any((c) => c['monthBps'] is Map);
    final field = byMonth ? 'monthBps' : 'retentionBps';
    final points = byMonth ? const ['1', '2', '3'] : const ['30', '60', '90'];
    String heading(String point) => byMonth ? s['anaRetMonth'].replaceFirst('{n}', point) : '${s['anaRetDay']} $point';
    final z = ZV31.of(context);
    TableRow row(List<String> cells, {required double height, required TextStyle style, Color? color}) => TableRow(
      decoration: BoxDecoration(
        color: color,
        border: Border(bottom: BorderSide(color: z.divider)),
      ),
      children: [
        for (final text in cells)
          Container(
            height: height,
            alignment: AlignmentDirectional.centerStart,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(text, style: style, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
      ],
    );
    final body = ZV31Text.body.copyWith(color: z.ink);
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: box.maxWidth < 600 ? 600 : box.maxWidth,
          child: Table(
            // Column shares of frame 127:251053.
            columnWidths: const {0: FlexColumnWidth(556), 1: FlexColumnWidth(160), 2: FlexColumnWidth(140), 3: FlexColumnWidth(140), 4: FlexColumnWidth(140)},
            children: [
              row(
                [s['anaRetCohort'], s['anaRetCustomers'], for (final point in points) heading(point)],
                height: 40,
                style: ZV31Text.label.copyWith(color: z.inkMuted),
                color: z.surfaceAlt,
              ),
              for (final c in cohorts)
                row(
                  [
                    _month(context, c['cohort']),
                    '${_int(c['customers']) ?? '—'}',
                    for (final point in points) anaBps(_int(((c[field] as Map?) ?? const {})[point]), separator: s.lang == 'en' ? '.' : ','),
                  ],
                  height: 52,
                  style: body,
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(alignment: AlignmentDirectional.centerStart, child: _period(s)),
        const SizedBox(height: ZSpace.md),
        FutureBuilder<Map<String, dynamic>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const ZSkeleton(height: 160);
            if (snap.hasError || snap.data == null) {
              return ZErrorState(
                key: const Key('ana-ret-error'),
                title: s['dirFailed'],
                message: s['dirFailed'],
                retryLabel: s['retry'],
                onRetry: () => setState(() {
                  _future = _load();
                }),
              );
            }
            final d = snap.data!;
            final f = (d['funnel'] as Map?)?.cast<String, dynamic>() ?? const {};
            final r = (d['rates'] as Map?)?.cast<String, dynamic>() ?? const {};
            final pr = (d['previousRates'] as Map?)?.cast<String, dynamic>() ?? const {};
            final cohorts = [for (final e in (d['cohorts'] as List? ?? const [])) (e as Map).cast<String, dynamic>()];
            final hasEvents = d['hasClientEvents'] == true;

            String percent(Object? bps) => anaBps(_int(bps), separator: s.lang == 'en' ? '.' : ',');
            Widget funnelKpi(String key, String label, String field) => V31Surface(
              child: V31Kpi(key: Key(key), label: label, value: _int(f[field]) == null ? '—' : groupAmount(_int(f[field])!)),
            );
            Widget rateKpi(String key, String label, String field) => V31Surface(
              child: V31Kpi(key: Key(key), label: label, value: percent(r[field]), hint: '(${percent(pr[field])})'),
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!hasEvents)
                  Padding(
                    padding: const EdgeInsets.only(bottom: ZSpace.md),
                    child: Text(
                      s['anaRetNoEvents'],
                      key: const Key('ana-ret-no-events'),
                      style: t.bodySmall?.copyWith(color: z.muted),
                    ),
                  ),
                anaStrip(context, [
                  funnelKpi('kpi-ret-views', s['anaRetViews'], 'serviceViews'),
                  funnelKpi('kpi-ret-started', s['anaRetStarted'], 'bookingStarted'),
                  funnelKpi('kpi-ret-requests', s['anaRetRequests'], 'requests'),
                  funnelKpi('kpi-ret-paid', s['anaRetPaid'], 'paid'),
                  funnelKpi('kpi-ret-completed', s['anaRetCompleted'], 'completed'),
                ]),
                const SizedBox(height: ZSpace.md),
                anaStrip(context, [
                  rateKpi('kpi-ret-conversion', s['anaRetConversion'], 'conversionBps'),
                  rateKpi('kpi-ret-retention', s['anaRetRetention30'], 'retention30Bps'),
                  rateKpi('kpi-ret-repeat', s['anaRetRepeat'], 'repeatBps'),
                  rateKpi('kpi-ret-churn', s['anaRetChurn'], 'churnBps'),
                ]),
                const SizedBox(height: ZSpace.md),
                V31Surface(
                  child: PCard(
                    key: const Key('ana-ret-cohorts'),
                    padding: EdgeInsets.zero,
                    clip: true,
                    child: cohorts.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.all(ZSpace.md),
                            child: Text(s['dashNoOrders'], style: t.bodyMedium),
                          )
                        : _cohortTable(context, s, cohorts),
                  ),
                ),
                const SizedBox(height: ZSpace.sm),
                Text(
                  s['anaRetPrevHint'],
                  key: const Key('ana-ret-note'),
                  style: t.bodySmall?.copyWith(color: z.muted),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}
