import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';

/// Server category codes to line icons; an unknown code gets the generic one.
IconData categoryIcon(String code) => switch (code) {
      'hair' => Icons.content_cut_rounded,
      'barber' => Icons.face_6_outlined,
      'coloring' => Icons.palette_outlined,
      'nails' => Icons.back_hand_outlined,
      'brows_lashes' => Icons.visibility_outlined,
      'makeup' => Icons.brush_outlined,
      'facial' => Icons.spa_outlined,
      'massage_body' => Icons.self_improvement_outlined,
      _ => Icons.auto_awesome_outlined,
    };

/// The 4x2 grid of the reference: seven categories in server order and «Все», which opens the whole list.
class CategoryTiles extends StatelessWidget {
  const CategoryTiles({super.key, required this.categories, required this.selected, required this.onSelected});
  final List<BeautyCategory> categories;
  final String? selected;
  final ValueChanged<String?> onSelected;

  Future<void> _all(BuildContext context) async {
    final s = Strings.of(context);
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          ListTile(key: const Key('category-any'), leading: const Icon(Icons.apps_rounded), title: Text(s['beAll']), onTap: () => Navigator.of(context).pop('')),
          for (final c in categories)
            ListTile(key: Key('category-sheet-${c.code}'), leading: Icon(categoryIcon(c.code)), title: Text(c.title), selected: c.id == selected, onTap: () => Navigator.of(context).pop(c.id)),
        ]),
      ),
    );
    if (picked != null) onSelected(picked.isEmpty ? null : picked);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final shown = categories.take(7).toList();
    // A category chosen from the sheet stays visible in the grid.
    final hidden = categories.skip(7).where((c) => c.id == selected).firstOrNull;
    if (hidden != null) shown[shown.length - 1] = hidden;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: u(37)),
      child: LayoutBuilder(builder: (context, box) {
        final gap = u(16);
        final width = (box.maxWidth - gap * 3) / 4;
        Widget tile(Key key, IconData icon, String title, bool on, VoidCallback onTap) => SizedBox(
              width: width,
              child: Material(
                key: key,
                color: on ? ZHomeColors.of(context).accentSoft : ZHomeColors.of(context).tile,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(u(28)), side: on ? BorderSide(color: ZHomeColors.of(context).accent, width: 1.6) : BorderSide.none),
                clipBehavior: Clip.antiAlias,
                child: InkWell(onTap: onTap, child: Padding(padding: EdgeInsets.symmetric(horizontal: u(6), vertical: u(18)), child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: u(116)),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(icon, color: ZHomeColors.of(context).icon, size: u(52)),
                    SizedBox(height: u(10)),
                    Text(title, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(24), weight: FontWeight.w700, color: ZHomeColors.of(context).ink, height: 1.15)),
                  ]),
                ))),
              ),
            );
        return Wrap(spacing: gap, runSpacing: gap, children: [
          for (final c in shown)
            tile(Key('category-${c.code}'), categoryIcon(c.code), c.title, c.id == selected, () => onSelected(c.id == selected ? null : c.id)),
          if (categories.isNotEmpty) tile(const Key('category-all'), Icons.apps_rounded, s['beAll'], false, () => _all(context)),
        ]);
      }),
    );
  }
}
