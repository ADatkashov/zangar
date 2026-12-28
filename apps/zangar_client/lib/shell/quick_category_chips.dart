import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../home/home_models.dart';

/// A horizontally scrolling row of category chips.
class QuickCategoryChips extends StatelessWidget {
  const QuickCategoryChips({super.key, required this.categories, required this.onOpen});

  final List<HomeCategory> categories;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (var i = 0; i < categories.length; i++) ...[
          if (i > 0) SizedBox(width: u(16)),
          ActionChip(
            key: Key('category-tile-${categories[i].id}'),
            backgroundColor: c.accentSoft,
            side: BorderSide.none,
            materialTapTargetSize: MaterialTapTargetSize.padded,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(u(40))),
            avatar: ZCategoryIcon(iconKey: categories[i].icon, size: u(34), color: c.accent),
            label: Text(categories[i].title, style: zHomeText(size: u(26), weight: FontWeight.w600, color: c.ink)),
            onPressed: () => onOpen(categories[i].id),
          ),
        ],
      ]),
    );
  }
}
