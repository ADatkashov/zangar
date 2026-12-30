import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import 'beauty_ui.dart';

/// Sort and availability: only what the public search supports.
Future<({String sort, bool today})?> showBeautyFilters(BuildContext context, {required String sort, required bool today}) {
  var chosen = sort;
  var free = today;
  final s = Strings.of(context);
  return showModalBottomSheet<({String sort, bool today})>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => ZHomeScale(
      unit: ZHomeScale.unitFor(MediaQuery.sizeOf(context).width),
      child: StatefulBuilder(builder: (context, setState) {
        final u = context.hpx;
        final c = ZHomeColors.of(context);
        return SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(u(37), 0, u(37), u(28)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s['beSortTitle'], style: zHomeText(size: u(34), weight: FontWeight.w800, color: c.ink)),
              SizedBox(height: u(16)),
              Wrap(spacing: u(14), runSpacing: u(14), children: [
                for (final (key, label) in [('rating', 'beSortRating'), ('name', 'beSortName'), if (sort == 'distance') ('distance', 'beSortDistance')])
                  BeautyChip(key: Key('sort-$key'), label: s[label], selected: chosen == key, onTap: () => setState(() => chosen = key)),
              ]),
              SwitchListTile.adaptive(key: const Key('filter-today'), contentPadding: EdgeInsets.zero, title: Text(s['beToday']), value: free, onChanged: (v) => setState(() => free = v)),
              SizedBox(height: u(12)),
              BeautyButton(key: const Key('filters-apply'), label: s['beApply'], onPressed: () => Navigator.of(context).pop((sort: chosen, today: free))),
            ]),
          ),
        );
      }),
    ),
  );
}
