import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../marketing/ops/content_api.dart';
import '../../../marketing/ops/store_api.dart';
import '../../admins/admin_parts.dart' show inlineButton;
import '../../localization/loc.dart';
import 'ops_load.dart';
import 'ops_widgets.dart';
import 'store_problems.dart';

/// Server validation of one library text for the destinations its type fits; runs on request, on any status.
class StoreCheckCard extends StatefulWidget {
  const StoreCheckCard({super.key, required this.api, required this.item});
  final StoreApi api;
  final ContentItem item;

  @override
  State<StoreCheckCard> createState() => _StoreCheckCardState();
}

class _StoreCheckCardState extends State<StoreCheckCard> {
  String? _target;

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final targets = [
      for (final t in storeTargets)
        if (storeTypes(t).contains(widget.item.type)) t,
    ];
    if (targets.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        OpsTitle(l['mk.store.check']),
        Wrap(
          spacing: ZSpace.xs,
          runSpacing: ZSpace.xs,
          children: [
            for (final t in targets)
              OutlinedButton(key: Key('store-check-$t'), style: inlineButton, onPressed: () => setState(() => _target = t), child: Text(l['mk.store.$t'])),
          ],
        ),
        if (_target != null)
          OpsLoad<List<StoreProblem>>(
            key: ValueKey('${_target!}-${widget.item.version}'),
            prefix: 'store-check',
            compact: true,
            load: () => widget.api.check(widget.item.id, _target!),
            builder: (context, problems, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (problems.isEmpty) Text(l['mk.store.ok'], key: const Key('store-check-ok')),
                for (final p in problems) Text(problemText(l, p)),
              ],
            ),
          ),
      ],
    );
  }
}
