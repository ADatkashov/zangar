import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../admin/access.dart' show Perm;
import '../../../admin/access_scope.dart';
import '../../../marketing/ops/market_api.dart';
import '../../admins/admin_parts.dart' show inlineButton;
import '../../localization/loc.dart';
import '../marketing_format.dart';
import 'ops_dialogs.dart';
import 'ops_load.dart';
import 'ops_widgets.dart';

/// One observation. Its kind is told by label, icon and colour, never colour alone; a non-fact says it is unverified.
class ObservationCard extends StatelessWidget {
  const ObservationCard({super.key, required this.api, required this.o, required this.onArchived});
  final MarketApi api;
  final Observation o;
  final VoidCallback onArchived;

  Future<void> _archive(BuildContext context) async {
    final l = Loc.of(context);
    final ok = await opsConfirm(context, title: l['mo.mi.archive'], message: l['mo.mi.archiveBody'], confirmLabel: l['mo.mi.archive']);
    if (ok == null || !context.mounted) return;
    if (await runOps(context, () => api.archive(o.id))) onArchived();
  }

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final t = Theme.of(context).textTheme;
    final fact = o.kind == 'confirmed_fact';
    final (status, icon) = switch (o.kind) {
      'confirmed_fact' => (ZStatusKind.success, Icons.verified_outlined),
      'assumption' => (ZStatusKind.pending, Icons.help_outline),
      _ => (ZStatusKind.confirmed, Icons.lightbulb_outline),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.sm),
      child: ZCard(
        key: Key('mi-obs-${o.id}'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: ZSpace.xs, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            ExcludeSemantics(child: Icon(icon, size: 20)),
            ZStatusBadge(key: Key('mi-kind-of-${o.id}'), kind: status, label: l['mo.kind.${o.kind}']),
            if (o.origin == 'ai') ZStatusBadge(kind: ZStatusKind.neutral, label: l['mo.mi.ai']),
            Text([codeLabel(l, 'mo.cat', o.category), ?o.competitorName, ?o.city].join(' · '), style: t.bodySmall),
          ]),
          const SizedBox(height: ZSpace.xs),
          Text(o.title, style: t.titleSmall),
          Text(o.body),
          if (!fact) OpsNote(l['mo.mi.unverified']),
          if (o.sourceUrl != null) OpsLink(o.sourceUrl!) else OpsNote(l['mo.mi.noSource']),
          if (o.retrievedOn != null) Text('${l['mo.mi.retrieved']}: ${o.retrievedOn}', style: t.bodySmall),
          if (!o.archived && AccessScope.can(context, Perm.marketingWrite))
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(key: Key('mi-archive-${o.id}'), style: inlineButton, onPressed: () => _archive(context), child: Text(l['mo.mi.archive'])),
            ),
        ]),
      ),
    );
  }
}

class CompetitorList extends StatelessWidget {
  const CompetitorList({super.key, required this.api});
  final MarketApi api;

  @override
  Widget build(BuildContext context) => OpsLoad<List<Competitor>>(
    prefix: 'comp',
    load: api.competitors,
    builder: (context, items, _) {
      final l = Loc.of(context);
      if (items.isEmpty) return OpsEmpty(key: const Key('comp-empty'), title: l['mo.mi.noCompetitors']);
      return ListView(padding: const EdgeInsets.all(ZSpace.md), children: [
        OpsTable(
          columns: [
            (title: l['mo.name'], flex: 22),
            (title: l['mo.direction'], flex: 16),
            (title: l['mo.mi.website'], flex: 34),
            (title: l['mo.note'], flex: 28),
          ],
          rows: [
            for (final c in items)
              (
                key: 'comp-${c.id}',
                cells: [
                  Text(c.active ? c.name : '${c.name} (${l['mo.mi.inactive']})', style: Theme.of(context).textTheme.titleSmall),
                  Text(c.direction == null ? '—' : codeLabel(l, 'mo.dir', c.direction!)),
                  c.website == null ? const Text('—') : OpsLink(c.website!),
                  Text(c.note ?? ''),
                ],
                action: null,
                onTap: null,
              ),
          ],
        ),
      ]);
    },
  );
}
