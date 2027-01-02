import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import 'beauty_ui.dart';

/// Sort and category of the public search, on its own screen. Null when left without applying.
Future<({String sort, String? categoryId})?> openBeautyFilters(
  BuildContext context, {
  required String sort,
  required String? categoryId,
  required List<BeautyCategory> categories,
}) =>
    Navigator.of(context).push(MaterialPageRoute<({String sort, String? categoryId})>(
      builder: (_) => _FiltersScreen(sort: sort, categoryId: categoryId, categories: categories),
    ));

class _FiltersScreen extends StatefulWidget {
  const _FiltersScreen({required this.sort, required this.categoryId, required this.categories});
  final String sort;
  final String? categoryId;
  final List<BeautyCategory> categories;

  @override
  State<_FiltersScreen> createState() => _FiltersScreenState();
}

class _FiltersScreenState extends State<_FiltersScreen> {
  late String _sort = widget.sort;
  late String? _category = widget.categoryId;

  Widget _sortRow(BuildContext context, String key, String label) {
    final z = ZV31.of(context);
    final on = _sort == key;
    return Semantics(
      button: true,
      selected: on,
      inMutuallyExclusiveGroup: true,
      child: InkWell(
        key: Key('sort-$key'),
        onTap: () => setState(() => _sort = key),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(children: [
              Expanded(child: Text(label, style: ZV31Text.subtitle.copyWith(color: z.ink))),
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: on ? z.primary : z.controlBorder, width: on ? 7 : 2)),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  /// Section headings sit closer here than elsewhere (127:104788).
  Widget _heading(BuildContext context, String text) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 8),
        child: Semantics(header: true, child: Text(text, style: ZV31Text.section.copyWith(color: ZV31.of(context).ink))),
      );

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return BeautyPage(
      bottom: (context) => BeautyDock(
        child: BeautyButton(key: const Key('filters-apply'), label: s['beApply'], onPressed: () => Navigator.of(context).pop((sort: _sort, categoryId: _category))),
      ),
      builder: (context) => Column(children: [
        beautyAppBar(context, s['beFilterTitle'], s['detailsBack']),
        Expanded(
          child: ListView(key: const Key('beauty-filter-list'), children: [
            _heading(context, s['beSortTitle']),
            _sortRow(context, 'rating', s['beSortRating']),
            _sortRow(context, 'name', s['beSortName']),
            _sortRow(context, 'distance', s['beSortDistance']),
            if (widget.categories.isNotEmpty) ...[
              _heading(context, s['beCategories']),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Wrap(spacing: 8, runSpacing: 4, children: [
                  for (final c in widget.categories)
                    BeautyChip(
                      key: Key('category-${c.code}'),
                      label: c.title,
                      selected: c.id == _category,
                      onTap: () => setState(() => _category = c.id == _category ? null : c.id),
                    ),
                ]),
              ),
            ],
            const SizedBox(height: 24),
          ]),
        ),
      ]),
    );
  }
}
