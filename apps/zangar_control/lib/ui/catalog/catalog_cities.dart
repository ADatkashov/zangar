import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../catalog/catalog_api.dart';
import '../localization/loc.dart';
import '../section_layout.dart' show isCompactWidth;
import 'catalog_parts.dart';
import '../control_palette.dart';

/// Availability by city (slot 059, refs 027/102): "by category" is a matrix of categories against active cities, "by
/// city" the list of cities. A cell is the number of published offers, so the view is read-only: a city is served when a
/// partner publishes an offer there and the platform has no per-city service switch. Counts come from the loaded list
/// (server cap), so they are a lower bound.
class CatalogCitiesView extends StatefulWidget {
  const CatalogCitiesView({super.key, required this.cities, required this.categories, required this.services});
  final List<CityRow> cities;
  final List<Category> categories;
  final List<CatalogService> services;

  @override
  State<CatalogCitiesView> createState() => _CatalogCitiesViewState();
}

class _CatalogCitiesViewState extends State<CatalogCitiesView> {
  static const _name = 240.0, _reach = 130.0, _cell = 112.0;
  final _horizontal = ScrollController();
  String _query = '';
  bool? _matrix; // null: the matrix on wide screens, the city list on phones

  @override
  void dispose() {
    _horizontal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Loc.of(context);
    final matrix = _matrix ?? !isCompactWidth(context);
    return ListView(
      key: const Key('cat-cities-list'),
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        Wrap(
          spacing: ZSpace.xs,
          runSpacing: ZSpace.xs,
          children: [
            ChoiceChip(
              key: const Key('cat-cities-by-category'),
              label: Text('${s['gapByCategory']} (${widget.categories.length})'),
              selected: matrix,
              onSelected: (_) => setState(() => _matrix = true),
            ),
            ChoiceChip(
              key: const Key('cat-cities-by-city'),
              label: Text('${s['gapByCity']} (${widget.cities.length})'),
              selected: !matrix,
              onSelected: (_) => setState(() => _matrix = false),
            ),
          ],
        ),
        const SizedBox(height: ZSpace.md),
        if (matrix) ..._matrixBody(s) else ..._cityCards(s),
      ],
    );
  }

  List<Widget> _cityCards(Loc s) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return [
      for (final city in widget.cities)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: ZCard(
            key: Key('cat-city-${city.slug}'),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(color: catViolet.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
                  child: const Icon(Icons.location_city_outlined, size: 19, color: catViolet),
                ),
                const SizedBox(width: ZSpace.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(city.name, style: t.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                      Text(
                        '${city.slug} · ${s['catCityServices']}: ${widget.services.where((c) => c.city == city.slug && c.active).length}'
                        ' · ${s['catCityPartners']}: ${widget.services.where((c) => c.city == city.slug).map((c) => c.partnerName).toSet().length}',
                        style: t.bodySmall?.copyWith(color: z.muted),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
    ];
  }

  List<Widget> _matrixBody(Loc s) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final counts = <String, int>{};
    for (final v in widget.services) {
      if (v.active) counts['${v.categoryId}|${v.city}'] = (counts['${v.categoryId}|${v.city}'] ?? 0) + 1;
    }
    final q = _query.trim().toLowerCase();
    final head = t.bodySmall?.copyWith(color: z.muted, fontWeight: FontWeight.w700);
    Widget fixed(double width, Widget child) => SizedBox(width: width, child: child);
    return [
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: TextField(
          key: const Key('cat-coverage-search'),
          onChanged: (v) => setState(() => _query = v),
          decoration: InputDecoration(hintText: s['gapSearchCategory'], prefixIcon: const Icon(Icons.search), isDense: true),
        ),
      ),
      const SizedBox(height: ZSpace.md),
      LayoutBuilder(
        builder: (context, bounds) {
          final needed = _name + _reach + _cell * widget.cities.length + ZSpace.md * 2;
          return Scrollbar(
            controller: _horizontal,
            child: SingleChildScrollView(
              controller: _horizontal,
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: needed > bounds.maxWidth ? needed : bounds.maxWidth,
                child: CatalogTableCard(
                  header: Row(
                    children: [
                      fixed(_name, Text(s['catThCategory'], style: head)),
                      fixed(_reach, Text(s['gapReach'], style: head)),
                      for (final city in widget.cities)
                        fixed(_cell, Text(city.name, style: head, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis)),
                    ],
                  ),
                  rows: [
                    for (final c in widget.categories)
                      if (q.isEmpty || c.title(s.lang).toLowerCase().contains(q))
                        Padding(
                          key: Key('cat-coverage-${c.id}'),
                          padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.sm),
                          child: Row(
                            children: [
                              fixed(_name, Align(alignment: Alignment.centerLeft, child: catalogPill(context, c.title(s.lang)))),
                              fixed(
                                _reach,
                                Text(
                                  '${widget.cities.where((city) => counts.containsKey('${c.id}|${city.slug}')).length} ${s['gapOf']} ${widget.cities.length}',
                                ),
                              ),
                              for (final city in widget.cities) fixed(_cell, Center(child: _value(counts['${c.id}|${city.slug}']))),
                            ],
                          ),
                        ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
      const SizedBox(height: ZSpace.sm),
      Text(s['gapCoverageNote'], style: t.bodySmall?.copyWith(color: z.muted)),
    ];
  }

  Widget _value(int? n) {
    if (n == null) return Icon(Icons.remove, size: 18, color: ZangarColors.of(context).muted);
    const green = controlGreen;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(color: green.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(999)),
      child: Text('$n', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: green, fontWeight: FontWeight.w700)),
    );
  }
}
