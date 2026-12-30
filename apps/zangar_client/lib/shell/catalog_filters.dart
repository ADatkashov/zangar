import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../catalog/catalog_repository.dart';
import '../ui/strings.dart';
import '../ui/ref_colors.dart';

/// Category filters of «Дом и ремонт»: the reference's tile grid while nothing is narrowed, then the compact
/// chips so the results keep the screen. Both use the same `catalog-filter-<id>` keys.
class CatalogFilters extends StatelessWidget {
  const CatalogFilters({super.key, required this.filters, required this.selected, required this.narrowed, required this.icons, required this.onSelect});
  final List<CatalogFilter> filters;
  final String? selected;
  final bool narrowed;

  /// Server icon key per category id; unknown ones get the generic contour icon.
  final Map<String, String?> icons;
  final ValueChanged<String?> onSelect;

  @override
  Widget build(BuildContext context) {
    final u = context.hpx;
    final s = Strings.of(context);
    // Large text needs the chips: four tiles across would cut the category names.
    final grid = !narrowed && filters.isNotEmpty && !zLargeText(context);
    return Padding(
      padding: EdgeInsets.only(bottom: u(28)),
      child: SizedBox(
        width: double.infinity,
        child: grid ? _grid(context) : SingleChildScrollView(
          key: const Key('catalog-filters'),
          padding: EdgeInsets.symmetric(horizontal: u(30)),
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            _chip(context, null, s['homeAll']),
            for (final filter in filters) ...[SizedBox(width: u(8)), _chip(context, filter.id, filter.title)],
          ]),
        ),
      ),
    );
  }

  Widget _grid(BuildContext context) => LayoutBuilder(
        // The tiles keep the proportions of Home, whose reference canvas they come from.
        builder: (context, box) => ZHomeScale(unit: ZHomeScale.unitFor(box.maxWidth), child: Builder(builder: _tiles)),
      );

  Widget _tiles(BuildContext context) {
    final u = context.hpx;
    return Padding(
      key: const Key('catalog-filters'),
      padding: EdgeInsets.symmetric(horizontal: u(37)),
      child: LayoutBuilder(builder: (context, box) {
        final gap = u(12);
        final width = (box.maxWidth - gap * 3) / 4;
        return Wrap(spacing: gap, runSpacing: gap, children: [
          for (final f in filters)
            SizedBox(width: width, child: ZCategoryTile(key: Key('catalog-filter-${f.id}'), iconKey: icons[f.id], title: f.title, onTap: () => onSelect(f.id))),
        ]);
      }),
    );
  }

  Widget _chip(BuildContext context, String? id, String title) {
    final u = context.hpx;
    final colors = ZHomeColors.of(context);
    final selected = id == this.selected;
    final radius = BorderRadius.circular(u(28));
    return Semantics(
      selected: selected,
      button: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: selected ? ZV2.primary : colors.tile,
          borderRadius: radius,
          border: selected ? null : Border.all(color: colors.cardBorder),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: Key('catalog-filter-${id ?? 'all'}'),
            borderRadius: radius,
            onTap: () => onSelect(id),
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: u(92), minHeight: 28),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: u(24),
                  vertical: u(13),
                ),
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  style: zHomeText(
                    size: u(18.5),
                    weight: FontWeight.w600,
                    color: selected ? onAccent(context) : colors.ink,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
