import '../strings.dart';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../catalog/catalog_api.dart';
import '../localization/loc.dart';
import '../people_v31.dart';
import '../section_layout.dart' show isCompactWidth;
import 'catalog_v31.dart';

/// By city, the frame (127:250814) draws two chips instead of the section ones; by category leads back to them.
class CoverageChips extends StatelessWidget {
  const CoverageChips({super.key, required this.onByCategory});
  final VoidCallback onByCategory;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    children: [
      V31Chip(key: const Key('cat-seg-categories'), label: catText(context, 'byCategory'), selected: false, onTap: onByCategory),
      V31Chip(key: const Key('cat-seg-cities'), label: catText(context, 'byCity'), selected: true, onTap: () {}),
    ],
  );
}

/// Availability by city (frame 127:250814): a matrix of categories against active cities. A cell is the number of published offers, so the view is read-only: a city is served when a
/// partner publishes an offer there and the platform has no per-city service switch. Counts come from the loaded list
/// (server cap), so they are a lower bound.
class CatalogCitiesView extends StatefulWidget {
  const CatalogCitiesView({super.key, required this.cities, required this.categories, required this.services, this.leading});

  /// The section chips: the search sits on their row (frame 127:250814).
  final Widget? leading;
  final List<CityRow> cities;
  final List<Category> categories;
  final List<CatalogService> services;

  @override
  State<CatalogCitiesView> createState() => _CatalogCitiesViewState();
}

class _CatalogCitiesViewState extends State<CatalogCitiesView> {
  static const _name = 240.0, _reach = 171.0, _cell = 160.0, _minCell = 96.0;
  final _horizontal = ScrollController();
  final _search = TextEditingController();
  String _query = '';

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
    final search = PSearch(
      key: const Key('cat-coverage-search'),
      controller: _search,
      hint: s['gapSearchCategory'],
      onChanged: (v) => setState(() => _query = v),
    );
    return ListView(
      key: const Key('cat-cities-list'),
      padding: EdgeInsets.all(compact ? ZSpace.md : 0),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: widget.leading ?? const SizedBox.shrink()),
            const SizedBox(width: 12),
            SizedBox(width: 320, child: search),
          ],
        ),
        const SizedBox(height: 16),
        ..._matrixBody(s),
      ],
    );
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
          final share = widget.cities.isEmpty ? _cell : (bounds.maxWidth - _name - _reach) / widget.cities.length;
          final cell = share.clamp(_minCell, _cell);
          final needed = _name + _reach + cell * widget.cities.length;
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
                    for (final city in widget.cities) V31Column(city.name, width: cell),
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
  const CatalogCitiesTab({super.key, required this.future, required this.categories, required this.services, required this.onRetry, this.leading});
  final Widget? leading;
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
        // Until the matrix is there the chips stand alone above the state.
        Widget under(Widget child) => leading == null
            ? child
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  leading!,
                  Expanded(child: child),
                ],
              );
        if (snapshot.connectionState != ConnectionState.done) {
          return under(
            ListView(
              padding: const EdgeInsets.all(ZSpace.md),
              children: const [
                Padding(
                  padding: EdgeInsets.only(bottom: ZSpace.md),
                  child: ZSkeleton(key: Key('cat-cities-loading'), height: 64),
                ),
              ],
            ),
          );
        }
        if (snapshot.hasError) {
          return under(
            SingleChildScrollView(
              child: ZV31State.error(key: const Key('cat-cities-failed'), title: s['dirFailed'], action: s['retry'], onAction: onRetry),
            ),
          );
        }
        final cities = snapshot.data ?? const <CityRow>[];
        if (cities.isEmpty) {
          return under(
            SingleChildScrollView(
              child: ZV31State.empty(key: const Key('cat-cities-empty'), title: s['catCitiesEmpty']),
            ),
          );
        }
        return CatalogCitiesView(cities: cities, categories: categories, services: services, leading: leading);
      },
    );
  }
}
