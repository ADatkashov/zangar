import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../catalog/catalog_repository.dart';
import '../home/v31_widgets.dart';
import '../ui/strings.dart';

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
  Widget build(BuildContext context) => AccountTheme(builder: _content);

  Widget _content(BuildContext context) {
    final s = Strings.of(context);
    // Large text needs the chips: four tiles across would cut the category names.
    final grid = !narrowed && filters.isNotEmpty && !zLargeText(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SizedBox(
        width: double.infinity,
        child: grid ? _grid(context) : SingleChildScrollView(
          key: const Key('catalog-filters'),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            _chip(context, null, s['homeAll']),
            for (final filter in filters) ...[const SizedBox(width: 8), _chip(context, filter.id, filter.title)],
          ]),
        ),
      ),
    );
  }

  Widget _grid(BuildContext context) => Padding(
        key: const Key('catalog-filters'),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: LayoutBuilder(builder: (context, box) {
          final z = ZV31.of(context);
          const gap = 12.0;
          final width = (box.maxWidth - gap * 2) / 3;
          return Wrap(spacing: gap, runSpacing: gap, children: [
            for (final f in filters)
              SizedBox(
                width: width,
                child: V31Card(
                  inkKey: Key('catalog-filter-${f.id}'),
                  onTap: () => onSelect(f.id),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Container(height: 56, color: z.surfaceAlt, alignment: Alignment.center, child: ZCategoryIcon(iconKey: icons[f.id], size: 28, color: z.primary)),
                    Padding(padding: const EdgeInsets.all(8), child: Text(f.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: ZV31Text.label.copyWith(color: z.ink))),
                  ]),
                ),
              ),
          ]);
        }),
      );

  Widget _chip(BuildContext context, String? id, String title) {
    final z = ZV31.of(context);
    final selected = id == this.selected;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? z.primarySoft : Colors.transparent,
        shape: StadiumBorder(side: BorderSide(color: selected ? z.primary : z.controlBorder)),
        child: InkWell(
          key: Key('catalog-filter-${id ?? 'all'}'),
          customBorder: const StadiumBorder(),
          onTap: () => onSelect(id),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 40),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
              child: Text(title, textAlign: TextAlign.center, style: ZV31Text.label.copyWith(color: selected ? z.onPrimarySoft : z.ink)),
            ),
          ),
        ),
      ),
    );
  }
}
