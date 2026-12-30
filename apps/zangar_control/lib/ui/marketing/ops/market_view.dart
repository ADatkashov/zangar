import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../admin/access.dart' show Perm;
import '../../../admin/access_scope.dart';
import '../../../marketing/ops/market_api.dart';
import '../../admins/admin_parts.dart' show FilterDrop, inlineButton;
import '../../form_page.dart';
import '../../localization/loc.dart';
import '../../orders_pager.dart';
import '../marketing_format.dart';
import 'market_cards.dart';
import 'market_forms.dart';
import 'ops_load.dart';
import 'ops_widgets.dart';

/// Market intelligence: observations (facts, assumptions, recommendations) and competitors.
class MarketView extends StatefulWidget {
  const MarketView({super.key, required this.api});
  final MarketApi api;

  @override
  State<MarketView> createState() => _MarketViewState();
}

class _MarketViewState extends State<MarketView> {
  String _part = 'obs';
  String _kind = '';
  String? _category;
  int _page = 0;
  int _size = 25;
  int _revision = 0;

  void _refilter(VoidCallback change) => setState(() {
    change();
    _page = 0;
  });

  Future<void> _add() async {
    final form = _part == 'obs' ? ObservationForm(api: widget.api) : CompetitorForm(api: widget.api);
    if (await pushFormPage(context, form) == true && mounted) setState(() => _revision++);
  }

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.xs),
        child: Wrap(spacing: ZSpace.sm, runSpacing: ZSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
          OpsChips(prefix: 'mi-part', values: {'obs': l['mo.mi.observations'], 'comp': l['mo.mi.competitors']}, selected: _part, onSelected: (v) => setState(() => _part = v)),
          if (AccessScope.can(context, Perm.marketingWrite))
            FilledButton.icon(
              key: const Key('mi-add'),
              style: inlineButton,
              onPressed: _add,
              icon: const Icon(Icons.add),
              label: Text(l[_part == 'obs' ? 'mo.mi.addObservation' : 'mo.mi.addCompetitor']),
            ),
        ]),
      ),
      Expanded(
        child: _part == 'comp'
            ? CompetitorList(key: ValueKey(_revision), api: widget.api)
            : OpsLoad<ObservationPage>(
                key: ValueKey('$_kind|$_category|$_page|$_size|$_revision'),
                prefix: 'mi',
                load: () => widget.api.observations(kind: _kind, category: _category ?? '', offset: _page * _size, limit: _size),
                builder: _observations,
              ),
      ),
    ]);
  }

  Widget _observations(BuildContext context, ObservationPage d, VoidCallback reload) {
    final l = Loc.of(context);
    return ListView(key: const Key('mi-scroll'), padding: const EdgeInsets.all(ZSpace.md), children: [
      Wrap(spacing: ZSpace.sm, runSpacing: ZSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
        OpsChips(
          prefix: 'mi-kind',
          values: {'': l['mo.all'], for (final k in observationKinds) k: l['mo.kind.$k']},
          selected: _kind,
          onSelected: (v) => _refilter(() => _kind = v),
        ),
        FilterDrop(
          width: 220,
          label: l['mo.mi.category'],
          allLabel: l['mo.all'],
          value: _category,
          values: {for (final c in observationCategories) c: codeLabel(l, 'mo.cat', c)},
          onChanged: (v) => _refilter(() => _category = v),
        ),
      ]),
      const SizedBox(height: ZSpace.sm),
      if (d.items.isEmpty) OpsEmpty(key: const Key('mi-empty'), title: l['mo.mi.empty']),
      for (final o in d.items) ObservationCard(api: widget.api, o: o, onArchived: reload),
      OrdersPager(total: d.total, page: _page, size: _size, onPage: (n) => setState(() => _page = n), onSize: (n) => _refilter(() => _size = n)),
    ]);
  }
}
