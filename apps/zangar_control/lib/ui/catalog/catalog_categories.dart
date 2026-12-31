import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../catalog/catalog_api.dart';
import '../localization/loc.dart';
import 'catalog_parts.dart';

/// Categories tab (slot 049) as a ref-106 table. Service counts come from the loaded list, so they are a lower bound
/// when the server cap cuts it.
class CatalogCategoriesTable extends StatelessWidget {
  const CatalogCategoriesTable({super.key, required this.categories, required this.services, required this.onEdit});
  final List<Category> categories;
  final List<CatalogService> services;
  /// Null for an operator without catalog rights: the rows are then read-only.
  final void Function(Category)? onEdit;

  @override
  Widget build(BuildContext context) {
    final s = Loc.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return CatalogTableCard(
      header: Row(
        children: [
          catalogHead(context, s['catThCategory'], 30),
          catalogHead(context, s['gapTranslations'], 34),
          catalogHead(context, s['dirServices'], 10),
          catalogHead(context, s['gapOrder'], 10),
          catalogHead(context, s['catThStatus'], 16),
          catalogHead(context, s['gapActions'], 8),
        ],
      ),
      rows: [
        for (final c in categories)
          InkWell(
            key: Key('category-${c.id}'),
            onTap: onEdit == null ? null : () => onEdit!(c),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    flex: 30,
                    child: Text(c.title(s.lang), maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                  ),
                  Expanded(
                    flex: 34,
                    child: Text(
                      '${c.titleRu} · ${c.titleKk} · ${c.titleEn}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.bodySmall?.copyWith(color: z.muted),
                    ),
                  ),
                  Expanded(flex: 10, child: Text('${services.where((v) => v.categoryId == c.id).length}')),
                  Expanded(flex: 10, child: Text('${c.sortOrder}')),
                  Expanded(
                    flex: 16,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: ZStatusBadge(
                        kind: c.active ? ZStatusKind.success : ZStatusKind.declined,
                        label: c.active ? s['mktActiveSt'] : s['categoryHidden'],
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 8,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: onEdit == null ? const SizedBox.shrink() : IconButton(
                        tooltip: s['gapOpen'],
                        onPressed: () => onEdit!(c),
                        icon: const Icon(Icons.edit_outlined, size: 19),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
