import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../marketing/ops/options_api.dart';
import '../../../marketing/ops/store_api.dart';
import '../../localization/loc.dart';
import 'option_field.dart';
import 'ops_load.dart';
import 'ops_widgets.dart';
import 'store_problems.dart';

/// Approved and scheduled store (SEO/ASO) and landing texts, validated by the server, to copy into the store consoles.
/// Nothing is published from here.
class StoreView extends StatefulWidget {
  const StoreView({super.key, required this.api, required this.options});
  final StoreApi api;
  final OptionsApi options;

  @override
  State<StoreView> createState() => _StoreViewState();
}

class _StoreViewState extends State<StoreView> {
  String _target = storeTargets.first;
  String _city = '';
  String _vertical = '';

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    return ListView(
      key: const Key('store-scroll'),
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        OpsNote(l['mk.store.note']),
        OpsChips(
          prefix: 'store-target',
          values: {for (final t in storeTargets) t: l['mk.store.$t']},
          selected: _target,
          onSelected: (v) => setState(() => _target = v),
        ),
        const SizedBox(height: ZSpace.sm),
        OptionField(
          fieldKey: 'store-city',
          label: l['mo.scope.city'],
          multi: false,
          load: () => widget.options.cities(l.lang),
          selected: _city.isEmpty ? const [] : [_city],
          onChanged: (v) => setState(() => _city = v.firstOrNull ?? ''),
        ),
        const SizedBox(height: ZSpace.xs),
        OptionField(
          fieldKey: 'store-vertical',
          label: l['mk.link.vertical'],
          multi: false,
          load: () => widget.options.verticals(l.lang),
          selected: _vertical.isEmpty ? const [] : [_vertical],
          onChanged: (v) => setState(() => _vertical = v.firstOrNull ?? ''),
        ),
        OpsLoad<StoreExport>(
          key: ValueKey('$_target|$_city|$_vertical'),
          prefix: 'store',
          compact: true,
          load: () => widget.api.export(_target, city: _city, vertical: _vertical),
          builder: (context, d, _) => _result(context, d),
        ),
      ],
    );
  }

  Widget _result(BuildContext context, StoreExport d) {
    final l = Loc.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (d.verticalEnabled == false) OpsNote(l['mk.store.verticalOff']),
        if (d.items.isEmpty && d.skipped.isEmpty) OpsEmpty(key: const Key('store-empty'), title: l['mk.store.empty']),
        for (final i in d.items) ...[
          OpsTitle('${i.name} · v${i.version}'),
          for (final e in i.texts.entries)
            ZCard(
              key: Key('store-${i.id}-${e.key}'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(e.key.toUpperCase(), style: Theme.of(context).textTheme.labelLarge),
                  for (final (label, text) in [
                    ('mct.title', e.value.title),
                    ('mk.store.summary', e.value.summary),
                    ('mk.store.description', e.value.description),
                    ('mct.keywords', e.value.keywords ?? ''),
                  ])
                    if (text.isNotEmpty) ...[
                      Text(l[label], style: Theme.of(context).textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).muted)),
                      OpsLink(text),
                    ],
                ],
              ),
            ),
        ],
        if (d.skipped.isNotEmpty) ...[
          OpsTitle(l['mk.store.skipped']),
          for (final s in d.skipped)
            ZCard(
              key: Key('store-skipped-${s.id}'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(s.name, style: Theme.of(context).textTheme.titleSmall),
                  for (final p in s.problems) Text(problemText(l, p)),
                ],
              ),
            ),
        ],
      ],
    );
  }
}
