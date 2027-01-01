import 'package:material_ui/material_ui.dart';

import '../../catalog/catalog_api.dart';
import '../catalog_category_form.dart';
import '../people_v31.dart';
import '../strings.dart';
import 'catalog_v31.dart';

PTag _status(BuildContext context, Category c) =>
    PTag(tone: c.active ? PTone.success : PTone.neutral, label: catText(context, c.active ? 'active' : 'off'));

/// Desktop (127:246747): order, the three names and the status.
class CatalogCategoriesTable extends StatelessWidget {
  const CatalogCategoriesTable({super.key, required this.categories, required this.selectedId, required this.onTap});
  final List<Category> categories;
  final String? selectedId;
  final ValueChanged<Category>? onTap;

  @override
  Widget build(BuildContext context) => V31Table(
    columns: [
      V31Column(catText(context, 'order'), width: 90),
      V31Column(catText(context, 'nameRu'), flex: 11),
      V31Column(catText(context, 'nameKk'), flex: 9),
      V31Column(catText(context, 'nameEn'), flex: 8),
      V31Column(catText(context, 'status'), width: 140),
    ],
    rows: [
      for (final c in categories)
        V31Row(
          key: Key('category-${c.id}'),
          selected: c.id == selectedId,
          onTap: onTap == null ? null : () => onTap!(c),
          cells: [V31Cell('${c.sortOrder}'), V31Cell(c.titleRu), V31Cell(c.titleKk), V31Cell(c.titleEn), _status(context, c)],
        ),
    ],
  );
}

/// One category on a phone or an unframed screen.
class CatalogCategoryCard extends StatelessWidget {
  const CatalogCategoryCard({super.key, required this.category, required this.onTap});
  final Category category;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = category;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: PCard(
        padding: EdgeInsets.zero,
        clip: true,
        child: InkWell(
          key: Key('category-${c.id}'),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(child: V31Cell(c.title(Strings.of(context).lang), strong: true, sub: '${c.titleRu} · ${c.titleKk} · ${c.titleEn}')),
                const SizedBox(width: 8),
                _status(context, c),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The edit form beside the table.
class CatalogCategoryPanel extends StatelessWidget {
  const CatalogCategoryPanel({
    super.key,
    required this.api,
    required this.category,
    required this.services,
    required this.draft,
    required this.onDraft,
    required this.onSaved,
  });

  final CatalogApi api;
  final Category? category;
  final int? services;
  final Map<String, Object>? draft;
  final ValueChanged<Map<String, Object>?> onDraft;
  final ValueChanged<Category> onSaved;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: kCatalogPanelWidth,
    child: PCard(
      child: CategoryForm(
        key: ValueKey('category-form-${category?.id ?? ''}'),
        api: api,
        category: category,
        panel: true,
        services: services,
        draft: draft,
        onDraft: onDraft,
        onSaved: onSaved,
      ),
    ),
  );
}
