import '../strings.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../catalog/catalog_api.dart';
import '../localization/loc.dart';
import '../people_v31.dart';
import '../section_layout.dart' show isCompactWidth;
import 'catalog_v31.dart';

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
  static const _name = 240.0, _reach = 171.0, _cell = 160.0;
  final _horizontal = ScrollController();
  final _search = TextEditingController();
  String _query = '';
  bool? _matrix; // null: the matrix on wide screens, the city list on phones

  @override
  void dispose() {
    _horizontal.dispose();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Loc.of(context);
    final compact = isCompactWidth(context);
    final matrix = _matrix ?? !compact;
    final chips = Wrap(
      spacing: 8,
      children: [
        V31Chip(
          key: const Key('cat-cities-by-category'),
          label: '${s['gapByCategory']} (${widget.categories.length})',
          selected: matrix,
          onTap: () => setState(() => _matrix = true),
        ),
        V31Chip(
          key: const Key('cat-cities-by-city'),
          label: '${s['gapByCity']} (${widget.cities.length})',
          selected: !matrix,
          onTap: () => setState(() => _matrix = false),
        ),
      ],
    );
    final search = matrix
        ? SizedBox(
            width: 320,
            child: PSearch(
              key: const Key('cat-coverage-search'),
              controller: _search,
              hint: s['gapSearchCategory'],
              onChanged: (v) => setState(() => _query = v),
            ),
          )
        : null;
    return ListView(
      key: const Key('cat-cities-list'),
      padding: EdgeInsets.all(compact ? ZSpace.md : 0),
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [chips, ?search],
        ),
        const SizedBox(height: 16),
        if (matrix) ..._matrixBody(s) else ..._cityCards(s),
      ],
    );
  }

  List<Widget> _cityCards(Loc s) {
    final z = ZV31.of(context);
    return [
      for (final city in widget.cities)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: PCard(
            key: Key('cat-city-${city.slug}'),
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                ZV31Icon(ZV31Glyph.mapPin, size: 24, color: z.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: V31Cell(
                    city.name,
                    strong: true,
                    sub:
                        '${city.slug} · ${s['catCityServices']}: ${widget.services.where((c) => c.city == city.slug && c.active).length}'
                        ' · ${s['catCityPartners']}: ${widget.services.where((c) => c.city == city.slug).map((c) => c.partnerName).toSet().length}',
                  ),
                ),
              ],
            ),
          ),
        ),
    ];
  }

  List<Widget> _matrixBody(Loc s) {
    final z = ZV31.of(context);
    final counts = <String, int>{};
    for (final v in widget.services) {
      if (v.active) counts['${v.categoryId}|${v.city}'] = (counts['${v.categoryId}|${v.city}'] ?? 0) + 1;
    }
    final q = _query.trim().toLowerCase();
    return [
      LayoutBuilder(
        builder: (context, bounds) {
          final needed = _name + _reach + _cell * widget.cities.length;
          return Scrollbar(
            controller: _horizontal,
            child: SingleChildScrollView(
              controller: _horizontal,
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: needed > bounds.maxWidth ? needed : bounds.maxWidth,
                child: V31Table(
                  columns: [
                    V31Column(s['catThCategory']),
                    for (final city in widget.cities) V31Column(city.name, width: _cell),
                    V31Column(s['gapReach'], width: _reach),
                  ],
                  rows: [
                    for (final c in widget.categories)
                      if (q.isEmpty || c.title(s.lang).toLowerCase().contains(q))
                        V31Row(
                          key: Key('cat-coverage-${c.id}'),
                          cells: [
                            V31Cell(c.title(s.lang)),
                            for (final city in widget.cities) V31Cell('${counts['${c.id}|${city.slug}'] ?? 0}'),
                            V31Cell(
                              '${widget.cities.where((city) => counts.containsKey('${c.id}|${city.slug}')).length} ${s['gapOf']} ${widget.cities.length}',
                            ),
                          ],
                        ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
      const SizedBox(height: 12),
      Text(s['gapCoverageNote'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
    ];
  }
}

/// Cities availability (slot 059): active dictionary cities with live counts from
/// the loaded control services list (capped server-side — counts are a lower bound).
class CatalogCitiesTab extends StatelessWidget {
  const CatalogCitiesTab({super.key, required this.future, required this.categories, required this.services, required this.onRetry});
  final Future<List<CityRow>> future;
  final List<Category> categories;
  final List<CatalogService> services;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return FutureBuilder<List<CityRow>>(
      key: const Key('cat-cities-future'),
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return ListView(
            padding: const EdgeInsets.all(ZSpace.md),
            children: const [
              Padding(padding: EdgeInsets.only(bottom: ZSpace.md), child: ZSkeleton(key: Key('cat-cities-loading'), height: 64)),
            ],
          );
        }
        if (snapshot.hasError) {
          return SingleChildScrollView(
            child: ZV31State.error(key: const Key('cat-cities-failed'), title: s['dirFailed'], action: s['retry'], onAction: onRetry),
          );
        }
        final cities = snapshot.data ?? const <CityRow>[];
        if (cities.isEmpty) {
          return SingleChildScrollView(child: ZV31State.empty(key: const Key('cat-cities-empty'), title: s['catCitiesEmpty']));
        }
        return CatalogCitiesView(cities: cities, categories: categories, services: services);
      },
    );
  }
}
