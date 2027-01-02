import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../marketing/ops/growth_api.dart';
import '../../control_palette.dart';
import '../../localization/loc.dart';
import '../../section_layout.dart';
import '../marketing_format.dart';
import 'budget_labels.dart' show businessNow;
import 'ops_widgets.dart';

/// A figure the server sent as `null` is withheld, never zero.
String _n(Loc l, int? v) => v == null ? l['mg.hidden'] : spaced(v);
String _money(Loc l, int? v) => v == null ? l['mg.hidden'] : tenge(v);

/// Why a metric is missing: translated for the metrics Control knows, else the server's own words.
String _reason(Loc l, Unavailable u) {
  final key = 'mg.why.${u.metric}';
  final text = l[key];
  return text == key ? u.reason : text;
}

List<Widget> _footer(BuildContext context, GrowthScope scope, [List<Unavailable> unavailable = const []]) {
  final l = Loc.of(context);
  return [
    if (unavailable.isNotEmpty) ...[
      OpsTitle(l['mg.unavailable']),
      for (final u in unavailable)
        Padding(
          key: Key('growth-unavailable-${u.metric}'),
          padding: const EdgeInsets.only(bottom: ZSpace.xs),
          child: Text('${codeLabel(l, 'mg.metric', u.metric)}: ${_reason(l, u)}'),
        ),
    ],
    OpsNote(l['mg.suppressed'].replaceAll('{n}', '${scope.minGroupSize}')),
    if (scope.definitions.isNotEmpty) ...[
      OpsTitle(l['mg.definitions']),
      for (final e in scope.definitions.entries) OpsNote('${codeLabel(l, 'mg.def.name', e.key)}: ${_definition(l, e)}'),
    ],
  ];
}

String _definition(Loc l, MapEntry<String, String> e) {
  final key = 'mg.def.${e.key}';
  final text = l[key];
  return text == key ? e.value : text;
}

List<Widget> funnelBlocks(BuildContext context, Funnels d) {
  final l = Loc.of(context);
  final empty = d.funnels.every((f) => f.steps.every((s) => s.records == 0 && (s.people ?? 0) == 0));
  return [
    if (empty) OpsNote(l['mg.noRecords']),
    for (final f in d.funnels) ...[
      OpsTitle(codeLabel(l, 'mg.funnel', f.key)),
      if (f.steps.isEmpty) OpsNote(l['mg.noEvents']) else _funnel(context, f),
    ],
    ..._footer(context, d.scope, d.unavailable),
  ];
}

Widget _funnel(BuildContext context, Funnel f) {
  final l = Loc.of(context);
  final people = f.steps.any((s) => s.people != null);
  final largest = f.steps.fold(0, (m, s) => (s.records ?? 0) > m ? s.records! : m);
  return OpsTable(
    columns: [
      (title: l['mg.step'], flex: 40),
      (title: l['mg.records'], flex: 14),
      if (people) (title: l['mg.people'], flex: 14),
    ],
    rows: [
      for (final s in f.steps)
        (
          key: 'funnel-${f.key}-${s.key}',
          cells: [
            Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(codeLabel(l, 'mg.step', s.key), style: Theme.of(context).textTheme.titleSmall),
              // Size against the largest step of this funnel; no bar for a withheld or empty figure.
              if (largest > 0 && (s.records ?? 0) > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: ExcludeSemantics(child: LinearProgressIndicator(value: s.records! / largest, minHeight: 6, borderRadius: BorderRadius.circular(3))),
                ),
            ]),
            Text(_n(l, s.records)),
            if (people) Text(_n(l, s.people)),
          ],
          action: null,
          onTap: null,
        ),
    ],
  );
}

List<Widget> summaryBlocks(BuildContext context, GrowthSummary d) {
  final l = Loc.of(context);
  Widget kpi(String key, String value, IconData icon, Color tint) => zKpiTile(context, 'growth-kpi-$key', l['mg.kpi.$key'], value, icon, tint);
  final ctr = d.bannerCtrBps;
  final hours = d.medianHours;
  return [
    KpiStrip(children: [
      kpi('customers', _n(l, d.customers), Icons.people_outline, controlViolet),
      kpi('repeat', _n(l, d.repeatCustomers), Icons.replay, controlGreen),
      kpi('repeatRate', d.repeatRateBps == null ? l['mg.hidden'] : bps(d.repeatRateBps!), Icons.percent, controlGreen),
      kpi('firstOrder', hours == null ? l[d.firstOrderCustomers == null ? 'mg.hidden' : 'mg.noData'] : '${spaced(hours)} ${l['mg.hours']}', Icons.schedule, controlAmber),
    ]),
    const SizedBox(height: ZSpace.sm),
    OpsTitle('${l['mg.active']} · ${d.asOf}'),
    KpiStrip(children: [
      kpi('daily', _n(l, d.daily), Icons.today, controlViolet),
      kpi('weekly', _n(l, d.weekly), Icons.date_range, controlViolet),
      kpi('monthly', _n(l, d.monthly), Icons.calendar_month, controlViolet),
      kpi('ctr', ctr == null ? l['mg.noData'] : bps(ctr), Icons.ads_click, controlAmber),
    ]),
    ..._footer(context, d.scope, d.unavailable),
  ];
}

List<Widget> retentionBlocks(BuildContext context, Retention d) {
  final l = Loc.of(context);
  if (d.cohorts.isEmpty) return [OpsEmpty(key: const Key('growth-empty'), title: l['mg.noCohorts']), ..._footer(context, d.scope)];
  // A withheld cohort has no cells of its own; its columns come from the cohorts that do.
  final offsets = d.cohorts.fold(0, (m, c) => c.months.length > m ? c.months.length : m);
  return [
    SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        key: const Key('growth-cohorts'),
        dataRowMaxHeight: double.infinity,
        columnSpacing: ZSpace.lg,
        columns: [
          DataColumn(label: Text(l['mg.cohort'])),
          DataColumn(label: Text(l['mg.cohortSize'])),
          for (var i = 1; i <= offsets; i++) DataColumn(label: Text('+$i')),
        ],
        rows: [
          for (final c in d.cohorts)
            DataRow(cells: [
              DataCell(Text(c.month)),
              DataCell(Text(_n(l, c.size))),
              for (var i = 1; i <= offsets; i++) DataCell(Text(_cohortCell(l, c, i))),
            ]),
        ],
      ),
    ),
    ..._footer(context, d.scope),
  ];
}

/// Months from the cohort's month (`YYYY-MM`) to the current one.
int _elapsed(String month) {
  final now = businessNow();
  return (now.year - int.parse(month.substring(0, 4))) * 12 + now.month - int.parse(month.substring(5, 7));
}

/// Withheld for a small cohort, a dash for a month that has not come yet.
String _cohortCell(Loc l, Cohort c, int offset) {
  if (c.size == null) return offset > _elapsed(c.month) ? '—' : l['mg.hidden'];
  for (final m in c.months) {
    if (m.offset != offset) continue;
    final rate = m.rateBps;
    return m.customers == null || rate == null ? l['mg.hidden'] : '${spaced(m.customers!)} · ${bps(rate)}';
  }
  return '—';
}

List<Widget> revenueBlocks(BuildContext context, Revenue d) {
  final l = Loc.of(context);
  Widget value(String key, ServiceValue v) => ZCard(
    key: Key('growth-$key'),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(l['mg.$key'], style: Theme.of(context).textTheme.titleSmall),
      Text(_money(l, v.tenge), style: Theme.of(context).textTheme.headlineSmall),
      Text('${l['mg.orders']}: ${_n(l, v.orders)} · ${l['mg.withoutPrice']}: ${_n(l, v.withoutPrice)}'),
    ]),
  );
  final total = d.confirmed;
  return [
    value('stated', d.stated),
    const SizedBox(height: ZSpace.sm),
    value('completed', d.completed),
    OpsTitle(l['mg.payments']),
    OpsTable(
      columns: [
        (title: l['mg.mode'], flex: 20),
        (title: l['mg.paymentCount'], flex: 14),
        (title: l['mg.amount'], flex: 20),
        (title: l['mg.refunded'], flex: 20),
      ],
      rows: [
        for (final p in [total, ...d.byMode])
          (
            key: 'growth-mode-${p.mode}',
            cells: [
              Text(codeLabel(l, 'mg.mode', p.mode), style: Theme.of(context).textTheme.titleSmall),
              Text(_n(l, p.payments)),
              Text(_money(l, p.tenge)),
              Text(_money(l, p.refunded)),
            ],
            action: null,
            onTap: null,
          ),
      ],
    ),
    OpsTitle(l['mg.platform']),
    Text(_money(l, d.platformTenge), key: const Key('growth-platform'), style: Theme.of(context).textTheme.headlineSmall),
    ..._footer(context, d.scope),
  ];
}

List<Widget> supplyBlocks(BuildContext context, SupplyDemand d) {
  final l = Loc.of(context);
  if (d.cities.isEmpty) return [OpsEmpty(key: const Key('growth-empty'), title: l['mg.noCities']), ..._footer(context, d.scope)];
  return [
    OpsTable(
      columns: [
        (title: l['mo.scope.city'], flex: 18),
        (title: l['mg.offers'], flex: 12),
        (title: l['mg.partners'], flex: 12),
        (title: l['mg.specialists'], flex: 14),
        (title: l['mg.orders'], flex: 12),
        (title: l['mg.completedOrders'], flex: 13),
        (title: l['mg.customers'], flex: 12),
        (title: l['mg.perSpecialist'], flex: 16),
      ],
      rows: [
        for (final c in d.cities)
          (
            key: 'growth-city-row-${c.city}',
            cells: [
              Text(c.city == 'unknown' ? l['mg.unknownCity'] : c.city, style: Theme.of(context).textTheme.titleSmall),
              Text(spaced(c.offers)),
              Text(spaced(c.partners)),
              Text(spaced(c.specialists)),
              Text(_n(l, c.orders)),
              Text(_n(l, c.completed)),
              Text(_n(l, c.customers)),
              Text(c.perSpecialistX100 != null
                  ? (c.perSpecialistX100! / 100).toStringAsFixed(2)
                  : (c.orders == null ? l['mg.hidden'] : l['mg.noData'])),
            ],
            action: null,
            onTap: null,
          ),
      ],
    ),
    ..._footer(context, d.scope),
  ];
}
