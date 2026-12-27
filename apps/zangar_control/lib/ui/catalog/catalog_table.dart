import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../catalog/catalog_api.dart';
import '../localization/loc.dart';
import '../strings.dart' show formatWhen;
import 'catalog_parts.dart';

/// Wide services table of ref 106: sortable columns, publication state, row actions and paging over the loaded list.
/// The reference's thumbnails, bulk checkboxes, copy and delete actions have no contract and are not drawn.
class CatalogServicesTable extends StatefulWidget {
  const CatalogServicesTable({
    super.key,
    required this.items,
    required this.categoryTitle,
    required this.price,
    required this.cityName,
    required this.busy,
    required this.canPublish,
    required this.onOpen,
    required this.onToggleActive,
    required this.featuredButton,
  });

  final List<CatalogService> items;
  final String? Function(String? categoryId) categoryTitle;
  final String Function(int value) price;
  final String Function(String slug) cityName;
  final Set<String> busy;
  final bool canPublish;
  final void Function(CatalogService) onOpen;
  final void Function(CatalogService) onToggleActive;
  final Widget Function(CatalogService) featuredButton;

  @override
  State<CatalogServicesTable> createState() => _CatalogServicesTableState();
}

class _CatalogServicesTableState extends State<CatalogServicesTable> {
  static const sizes = [10, 25, 50];
  int _size = 10;
  int _page = 0;
  int? _sort; // 0 service, 1 category, 2 price, 3 created; null keeps the server order
  bool _ascending = true;

  void _sortBy(int column) => setState(() {
    _ascending = _sort == column ? !_ascending : true;
    _sort = column;
    _page = 0;
  });

  List<CatalogService> get _sorted {
    final list = [...widget.items];
    final column = _sort;
    if (column == null) return list;
    int compare(CatalogService a, CatalogService b) => switch (column) {
      0 => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
      1 => (widget.categoryTitle(a.categoryId) ?? '').compareTo(widget.categoryTitle(b.categoryId) ?? ''),
      2 => a.priceFrom.compareTo(b.priceFrom),
      _ => (a.createdAt ?? DateTime(0)).compareTo(b.createdAt ?? DateTime(0)),
    };
    list.sort((a, b) => _ascending ? compare(a, b) : compare(b, a));
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final s = Loc.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final all = _sorted;
    final pages = (all.length / _size).ceil().clamp(1, 1 << 20);
    final page = _page.clamp(0, pages - 1);
    Widget sortable(int column, String key, String text, int flex) => catalogHead(
      context,
      text,
      flex,
      key: Key(key),
      onSort: () => _sortBy(column),
      ascending: _sort == column ? _ascending : null,
    );
    return ListView(
      key: const Key('cat-services-table'),
      padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.md),
      children: [
        CatalogTableCard(
          header: Row(
            children: [
              sortable(0, 'cat-sort-service', s['catThService'], 26),
              sortable(1, 'cat-sort-category', s['catThCategory'], 17),
              sortable(2, 'cat-sort-price', s['catThPrice'], 13),
              catalogHead(context, s['catThStatus'], 17),
              sortable(3, 'cat-sort-created', s['catThCreated'], 13),
              catalogHead(context, s['gapActions'], 17),
            ],
          ),
          rows: [
            for (final c in all.skip(page * _size).take(_size))
              InkWell(
                key: Key('service-${c.id}'),
                onTap: () => widget.onOpen(c),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: 6),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 26,
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(color: catViolet.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
                              child: const Icon(Icons.handyman_outlined, size: 18, color: catViolet),
                            ),
                            const SizedBox(width: ZSpace.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(c.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                                  Text(
                                    '${c.partnerName} · ${widget.cityName(c.city)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: t.bodySmall?.copyWith(color: z.muted),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        flex: 17,
                        child: Align(alignment: Alignment.centerLeft, child: catalogPill(context, widget.categoryTitle(c.categoryId) ?? '—')),
                      ),
                      Expanded(flex: 13, child: Text('${s['catFrom']} ${widget.price(c.priceFrom)} ₸', maxLines: 1, overflow: TextOverflow.ellipsis)),
                      Expanded(
                        flex: 17,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: ZStatusBadge(
                            kind: c.active ? ZStatusKind.success : ZStatusKind.declined,
                            label: c.active ? s['catStPublished'] : s['catStHidden'],
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 13,
                        child: Text(c.createdAt == null ? '—' : formatWhen(s.lang, c.createdAt!), maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                      Expanded(
                        flex: 17,
                        child: Row(
                          children: [
                            IconButton(
                              key: Key('service-open-${c.id}'),
                              tooltip: s['gapOpen'],
                              onPressed: () => widget.onOpen(c),
                              icon: const Icon(Icons.edit_outlined, size: 19),
                            ),
                            widget.featuredButton(c),
                            if (widget.canPublish)
                              Flexible(
                                child: FittedBox(
                                  child: Switch(
                                    key: Key('service-switch-${c.id}'),
                                    value: c.active,
                                    onChanged: widget.busy.contains(c.id) ? null : (_) => widget.onToggleActive(c),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: ZSpace.sm),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: ZSpace.md,
          runSpacing: ZSpace.xs,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('${s['gapPerPage']}: ', style: t.bodySmall),
                SizedBox(
                  width: 84,
                  child: CatalogFilter(
                    key: const Key('cat-page-size'),
                    value: '$_size',
                    options: {for (final v in sizes) '$v': '$v'},
                    onSelected: (v) => setState(() {
                      _size = int.parse(v);
                      _page = 0;
                    }),
                  ),
                ),
                const SizedBox(width: ZSpace.md),
                Text('${s['gapFound']}: ${all.length}', key: const Key('cat-services-shown'), style: t.bodySmall),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  key: const Key('cat-page-prev'),
                  tooltip: s['gapPrevPage'],
                  onPressed: page == 0 ? null : () => setState(() => _page = page - 1),
                  icon: const Icon(Icons.chevron_left),
                ),
                Text('${page + 1} / $pages', key: const Key('cat-page')),
                IconButton(
                  key: const Key('cat-page-next'),
                  tooltip: s['gapNextPage'],
                  onPressed: page >= pages - 1 ? null : () => setState(() => _page = page + 1),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}
