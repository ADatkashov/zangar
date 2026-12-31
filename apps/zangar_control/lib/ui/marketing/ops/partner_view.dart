import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../marketing/ops/options_api.dart';
import '../../../marketing/ops/partner_leads_api.dart';
import '../../admins/admin_parts.dart' show inlineButton;
import '../../form_page.dart';
import '../../localization/loc.dart';
import '../../orders_pager.dart';
import '../marketing_format.dart';
import 'ops_load.dart';
import 'ops_widgets.dart';
import 'partner_card_screen.dart';
import 'partner_form.dart';
import 'partner_funnel_view.dart';
import 'partner_retention_note.dart';
import 'partner_stage.dart';

/// Partner leads list and funnel. The whole tab needs `PARTNER_LEADS`.
class PartnerView extends StatefulWidget {
  const PartnerView({super.key, required this.api, required this.options});
  final PartnerLeadsApi api;
  final OptionsApi options;

  @override
  State<PartnerView> createState() => _PartnerViewState();
}

class _PartnerViewState extends State<PartnerView> {
  String _part = 'list';
  String _stage = '';
  String _direction = '';
  bool _retention = false;
  int _page = 0;
  int _size = 25;
  int _revision = 0;

  void _refilter(VoidCallback change) => setState(() {
    change();
    _page = 0;
  });

  Future<void> _create() async {
    if (await pushFormPage(context, PartnerLeadForm(api: widget.api, options: widget.options)) == true && mounted) setState(() => _revision++);
  }

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.xs),
        child: Wrap(spacing: ZSpace.sm, runSpacing: ZSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
          OpsChips(prefix: 'lead-part', values: {'list': l['mo.lead.list'], 'funnel': l['mo.lead.funnel']}, selected: _part, onSelected: (v) => setState(() => _part = v)),
          FilledButton.icon(key: const Key('lead-create'), style: inlineButton, onPressed: _create, icon: const Icon(Icons.add), label: Text(l['mo.lead.create'])),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: ZSpace.md),
        child: PartnerRetentionNote(api: widget.api),
      ),
      Expanded(
        child: _part == 'funnel'
            ? PartnerFunnelView(key: ValueKey(_revision), api: widget.api)
            : OpsLoad<LeadPage>(
                key: ValueKey('$_stage|$_direction|$_retention|$_page|$_size|$_revision'),
                prefix: 'lead',
                load: () => widget.api.list(stage: _stage, direction: _direction, retentionDue: _retention, offset: _page * _size, limit: _size),
                builder: _list,
              ),
      ),
    ]);
  }

  Widget _list(BuildContext context, LeadPage d, VoidCallback reload) {
    final l = Loc.of(context);
    return ListView(key: const Key('lead-scroll'), padding: const EdgeInsets.all(ZSpace.md), children: [
      OpsChips(
        prefix: 'lead-stage',
        values: {'': l['mo.all'], for (final s in leadStages) s: l['mo.stage.$s']},
        selected: _stage,
        onSelected: (v) => _refilter(() => _stage = v),
      ),
      const SizedBox(height: ZSpace.xs),
      Wrap(spacing: ZSpace.xs, runSpacing: ZSpace.xs, children: [
        OpsChips(
          prefix: 'lead-dir',
          values: {'': l['mo.allDirections'], for (final s in leadDirections) s: l['mo.dir.$s']},
          selected: _direction,
          onSelected: (v) => _refilter(() => _direction = v),
        ),
        FilterChip(key: const Key('lead-retention'), label: Text(l['mo.lead.retentionDue']), selected: _retention, onSelected: (v) => _refilter(() => _retention = v)),
      ]),
      const SizedBox(height: ZSpace.sm),
      if (d.items.isEmpty) OpsEmpty(key: const Key('lead-empty'), title: l['mo.lead.empty']) else _table(context, d.items, reload),
      OrdersPager(total: d.total, page: _page, size: _size, onPage: (n) => setState(() => _page = n), onSize: (n) => _refilter(() => _size = n)),
    ]);
  }

  Widget _table(BuildContext context, List<LeadRow> items, VoidCallback reload) {
    final l = Loc.of(context);
    return OpsTable(
      columns: [
        (title: l['mo.lead.who'], flex: 26),
        (title: l['mo.status'], flex: 18),
        (title: l['mo.lead.type'], flex: 20),
        (title: l['mo.scope.city'], flex: 12),
        (title: l['mo.lead.source'], flex: 18),
        (title: l['mo.lead.next'], flex: 22),
      ],
      rows: [
        for (final r in items)
          (
            key: 'lead-${r.id}',
            cells: [
              Text(r.erased ? l['mo.lead.erased'] : [?r.organisation, ?r.contact].join(' · '), style: Theme.of(context).textTheme.titleSmall),
              ZStatusBadge(kind: leadStageKind(r.stage), label: l['mo.stage.${r.stage}']),
              Text('${codeLabel(l, 'mo.ltype', r.type)} · ${codeLabel(l, 'mo.dir', r.direction)}'),
              Text(r.city),
              Text(codeLabel(l, 'mo.lsrc', r.source)),
              Text([?r.nextAction, ?r.nextActionDue].join(' · ')),
            ],
            action: null,
            onTap: () async {
              await Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (_) => PartnerCardScreen(api: widget.api, id: r.id)));
              reload();
            },
          ),
      ],
    );
  }
}
