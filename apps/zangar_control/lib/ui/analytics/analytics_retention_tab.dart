import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../analytics/analytics_reports_api.dart';
import '../section_layout.dart';
import '../finance_v31.dart';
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
String anaBps(num? bps) => bps == null ? '—' : '${(bps / 100).toStringAsFixed(1).replaceAll('.0', '')}%';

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

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        anaPeriodChips(
          context,
          s,
          _days,
          (d) => setState(() {
            _days = d;
            _future = _load();
          }),
        ),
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
            final pf = (d['previousFunnel'] as Map?)?.cast<String, dynamic>() ?? const {};
            final r = (d['rates'] as Map?)?.cast<String, dynamic>() ?? const {};
            final pr = (d['previousRates'] as Map?)?.cast<String, dynamic>() ?? const {};
            final series = [for (final e in (d['series'] as List? ?? const [])) (e as Map).cast<String, dynamic>()];
            final cohorts = [for (final e in (d['cohorts'] as List? ?? const [])) (e as Map).cast<String, dynamic>()];
            final hasEvents = d['hasClientEvents'] == true;

            Widget funnelKpi(String key, String label, IconData icon, String field) => anaKpi(
              context,
              key,
              label,
              '${_int(f[field]) ?? '—'}${_int(pf[field]) == null ? '' : '  (${_int(pf[field])})'}',
              icon,
              anaViolet,
            );
            Widget rateKpi(String key, String label, IconData icon, String field) => anaKpi(
              context,
              key,
              label,
              '${anaBps(_int(r[field]))}${_int(pr[field]) == null ? '' : '  (${anaBps(_int(pr[field]))})'}',
              icon,
              anaGreen,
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
                KpiStrip(
                  children: [
                    funnelKpi('kpi-ret-views', s['anaRetViews'], Icons.visibility_outlined, 'serviceViews'),
                    funnelKpi('kpi-ret-started', s['anaRetStarted'], Icons.play_circle_outline, 'bookingStarted'),
                    funnelKpi('kpi-ret-requests', s['anaRetRequests'], Icons.receipt_long_outlined, 'requests'),
                    funnelKpi('kpi-ret-paid', s['anaRetPaid'], Icons.payments_outlined, 'paid'),
                    funnelKpi('kpi-ret-completed', s['anaRetCompleted'], Icons.check_circle_outline, 'completed'),
                  ],
                ),
                const SizedBox(height: ZSpace.md),
                KpiStrip(
                  children: [
                    rateKpi('kpi-ret-conversion', s['anaRetConversion'], Icons.filter_alt_outlined, 'conversionBps'),
                    rateKpi('kpi-ret-retention', s['anaRetRetention30'], Icons.replay_outlined, 'retention30Bps'),
                    rateKpi('kpi-ret-repeat', s['anaRetRepeat'], Icons.repeat, 'repeatBps'),
                    rateKpi('kpi-ret-churn', s['anaRetChurn'], Icons.person_off_outlined, 'churnBps'),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(top: ZSpace.xs),
                  child: Text(s['anaRetPrevHint'], style: t.bodySmall?.copyWith(color: z.muted)),
                ),
                const SizedBox(height: ZSpace.md),
                ZCard(
                  key: const Key('ana-ret-series'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s['anaRetSeries'], style: t.titleMedium),
                      const SizedBox(height: ZSpace.md),
                      if (series.isEmpty)
                        Text(s['dashNoOrders'], style: t.bodyMedium)
                      else
                        Semantics(
                          label: s['anaRetSeries'],
                          excludeSemantics: true,
                          child: SizedBox(
                            height: 120,
                            child: CustomPaint(
                              painter: AreaPainter([for (final e in series) _int(e['requests']) ?? 0]),
                              size: Size.infinite,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: ZSpace.md),
                ZCard(
                  key: const Key('ana-ret-cohorts'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(s['anaRetCohorts'], style: t.titleMedium),
                      const SizedBox(height: ZSpace.sm),
                      if (cohorts.isEmpty)
                        Text(s['dashNoOrders'], style: t.bodyMedium)
                      else
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: DataTable(
                            columnSpacing: ZSpace.md,
                            columns: [
                              DataColumn(label: Text(s['anaRetCohort'])),
                              DataColumn(label: Text(s['anaRetCustomers']), numeric: true),
                              for (final day in const ['0', '7', '14', '30', '60', '90'])
                                DataColumn(label: Text('D$day'), numeric: true),
                            ],
                            rows: [
                              for (final c in cohorts)
                                DataRow(
                                  cells: [
                                    DataCell(Text('${c['cohort']}')),
                                    DataCell(Text('${_int(c['customers']) ?? '—'}')),
                                    for (final day in const ['0', '7', '14', '30', '60', '90'])
                                      DataCell(Text(anaBps(_int(((c['retentionBps'] as Map?) ?? const {})[day])))),
                                  ],
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: ZSpace.md),
                Text(
                  s['anaRetNote'],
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
