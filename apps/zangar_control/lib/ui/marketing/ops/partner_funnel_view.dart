import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../marketing/ops/partner_leads_api.dart';
import '../../localization/loc.dart';
import '../marketing_format.dart';
import 'ops_load.dart';
import 'ops_widgets.dart';

/// Server funnel: counts per stage and conversion from the previous one (absent when that stage is empty).
class PartnerFunnelView extends StatelessWidget {
  const PartnerFunnelView({super.key, required this.api});
  final PartnerLeadsApi api;

  /// The server sends a ratio of the previous stage.
  static String _percent(double? v) => v == null ? '—' : '${(v * 100).toStringAsFixed(1)}%';

  @override
  Widget build(BuildContext context) => OpsLoad<Funnel>(
    prefix: 'funnel',
    load: api.funnel,
    builder: (context, f, _) {
      final l = Loc.of(context);
      if (f.total == 0) return OpsEmpty(key: const Key('funnel-empty'), title: l['mo.lead.empty']);
      return ListView(key: const Key('funnel-scroll'), padding: const EdgeInsets.all(ZSpace.md), children: [
        Text('${l['mo.lead.total']}: ${f.total} · ${l['mo.stage.LOST']}: ${f.lost}'),
        const SizedBox(height: ZSpace.sm),
        OpsTable(
          columns: [
            (title: l['mo.status'], flex: 34),
            (title: l['mo.funnel.current'], flex: 18),
            (title: l['mo.funnel.reached'], flex: 18),
            (title: l['mo.funnel.conversion'], flex: 30),
          ],
          rows: [
            for (final s in f.stages)
              (
                key: 'funnel-${s.stage}',
                cells: [Text(l['mo.stage.${s.stage}']), Text('${s.current}'), Text('${s.reached}'), Text(_percent(s.conversion))],
                action: null,
                onTap: null,
              ),
          ],
        ),
        if (f.lostByReason.isNotEmpty) ...[
          OpsTitle(l['mo.funnel.lostBy']),
          for (final e in f.lostByReason.entries) Text('${codeLabel(l, 'mo.lost', e.key)}: ${e.value}'),
        ],
        ..._groups(l, 'mo.funnel.bySource', f.bySource, (k) => codeLabel(l, 'mo.lsrc', k)),
        ..._groups(l, 'mo.funnel.byCity', f.byCity, (k) => k),
      ]);
    },
  );

  List<Widget> _groups(Loc l, String title, List<FunnelGroup> groups, String Function(String) label) => [
    if (groups.isNotEmpty) OpsTitle(l[title]),
    for (final g in groups) Text('${label(g.key)}: ${l['mo.lead.total']} ${g.total}, ${l['mo.stage.LOST']} ${g.lost}'),
  ];
}
