import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../catalog/catalog_api.dart';
import '../localization/loc.dart';
import '../people_v31.dart';
import '../section_layout.dart';
import '../strings.dart';
import '../v2_list.dart';
import 'catalog_v31.dart';

/// The desktop filter pills of the services list.
List<Widget> catalogFilterChips(
  BuildContext context, {
  required Map<String, String> cities,
  required Map<String, String> companies,
  required Map<String, String> categories,
  required String city,
  required String company,
  required String categoryId,
  required String status,
  required ValueChanged<String> onCity,
  required ValueChanged<String> onCompany,
  required ValueChanged<String> onCategory,
  required ValueChanged<String> onStatus,
}) {
  final s = Strings.of(context);
  return [
    PFilterChip(
      key: const Key('cat-filter-city'),
      label: catText(context, 'city'),
      value: cities.containsKey(city) ? city : '',
      neutral: '',
      options: {'': catText(context, 'allCities'), ...cities},
      onSelected: onCity,
    ),
    PFilterChip(
      key: const Key('cat-filter-company'),
      label: catText(context, 'company'),
      value: companies.containsKey(company) ? company : '',
      neutral: '',
      options: {'': catText(context, 'allCompanies'), ...companies},
      onSelected: onCompany,
    ),
    PFilterChip(
      key: const Key('cat-filter-category'),
      label: catText(context, 'category'),
      value: categoryId,
      neutral: '',
      options: {'': s['catAllCategories'], ...categories},
      onSelected: onCategory,
    ),
    PFilterChip(
      key: const Key('cat-filter-status'),
      label: catText(context, 'status'),
      value: status,
      neutral: 'all',
      options: {'all': s['catAllStatuses'], 'active': s['catStPublished'], 'hidden': s['catStHidden']},
      onSelected: onStatus,
    ),
  ];
}

/// Desktop (127:246659): search and the services table with the selected service beside it.
class CatalogServicesDesktop extends StatelessWidget {
  const CatalogServicesDesktop({
    super.key,
    required this.search,
    required this.items,
    required this.selected,
    required this.empty,
    required this.shown,
    required this.onRefresh,
    required this.categoryTitle,
    required this.cityName,
    required this.price,
    required this.busy,
    required this.editable,
    required this.hasEditor,
    required this.onSelect,
    required this.onOpen,
    required this.onToggleActive,
    required this.onToggleFeatured,
  });

  final Widget search;
  final List<CatalogService> items;
  final CatalogService? selected;
  final Widget empty;
  final Widget shown;
  final Future<void> Function() onRefresh;
  final String? Function(String? id) categoryTitle;
  final String Function(String slug) cityName;
  final String Function(int tenge) price;
  final Set<String> busy;
  final bool editable;
  final bool hasEditor;
  final ValueChanged<CatalogService> onSelect;
  final ValueChanged<CatalogService> onOpen;
  final ValueChanged<CatalogService> onToggleActive;
  final ValueChanged<CatalogService> onToggleFeatured;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            search,
            const SizedBox(height: 12),
            Expanded(
              child: items.isEmpty
                  ? empty
                  : RefreshIndicator(
                      onRefresh: onRefresh,
                      child: ListView(
                        key: const Key('cat-services-list'),
                        children: [_table(context), const SizedBox(height: 8), shown],
                      ),
                    ),
            ),
          ],
        ),
      ),
      if (selected != null) ...[const SizedBox(width: 16), _panel(context, selected!)],
    ],
  );

  Widget _table(BuildContext context) => V31Table(
    columns: [
      V31Column(catText(context, 'service'), flex: 1),
      V31Column(catText(context, 'company'), width: 148),
      V31Column(catText(context, 'city'), width: 100),
      V31Column(catText(context, 'priceFrom'), width: 108, end: true),
      V31Column(catText(context, 'status'), width: 140),
    ],
    rows: [
      for (final c in items)
        V31Row(
          key: Key('service-${c.id}'),
          selected: c.id == selected?.id,
          onTap: () => onSelect(c),
          cells: [
            V31Cell(
              c.title,
              strong: true,
              sub: [?categoryTitle(c.categoryId), if (c.featured) catText(context, 'featured')].join(' · '),
              subKey: Key('service-category-${c.id}'),
            ),
            V31Cell(c.partnerName),
            V31Cell(cityName(c.city)),
            V31Cell('${price(c.priceFrom)} ₸'),
            PTag(tone: c.active ? PTone.success : PTone.neutral, label: catText(context, c.active ? 'active' : 'off')),
          ],
        ),
    ],
  );

  /// The frame shows the service photo; the list contract carries none, so the panel has no picture.
  Widget _panel(BuildContext context, CatalogService c) {
    final z = ZV31.of(context);
    return V31Panel(
      key: const Key('cat-service-panel'),
      footer: OutlinedButton.icon(
        key: const Key('cat-open-editor'),
        style: outlineButton(context),
        onPressed: () => onOpen(c),
        icon: Icon(hasEditor ? Icons.edit_outlined : Icons.info_outline, size: 20),
        label: Text(catText(context, hasEditor ? 'openEditor' : 'about')),
      ),
      children: [
        Text(c.title, style: ZV31Text.title.copyWith(color: z.ink)),
        const SizedBox(height: 4),
        Text('${c.partnerName} · ${cityName(c.city)}', style: ZV31Text.caption.copyWith(color: z.inkMuted)),
        const SizedBox(height: 4),
        PLine(catText(context, 'category'), categoryTitle(c.categoryId) ?? '—'),
        PLine(catText(context, 'priceFrom'), '${price(c.priceFrom)} ₸'),
        if (editable) ...[
          V31Toggle(
            label: catText(context, 'inCatalog'),
            value: c.active,
            switchKey: Key('service-switch-${c.id}'),
            onChanged: busy.contains(c.id) ? null : (_) => onToggleActive(c),
          ),
          V31Toggle(
            label: catText(context, 'featuredSwitch'),
            value: c.featured,
            switchKey: Key('service-featured-${c.id}'),
            onChanged: busy.contains(c.id) ? null : (_) => onToggleFeatured(c),
          ),
          Text(catText(context, 'liveNote'), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
        ] else
          PLine(catText(context, 'status'), catText(context, c.active ? 'active' : 'off')),
      ],
    );
  }
}

/// Control Design V2 on a phone: search, with status and category chips opened on demand.
class CatalogMobileToolbar extends StatelessWidget {
  const CatalogMobileToolbar({
    super.key,
    required this.search,
    required this.open,
    required this.hasFilters,
    required this.status,
    required this.categoryId,
    required this.categories,
    required this.onQuery,
    required this.onToggle,
    required this.onReset,
    required this.onStatus,
    required this.onCategory,
  });

  final TextEditingController search;
  final bool open;
  final bool hasFilters;
  final String status;
  final String categoryId;
  final Map<String, String> categories;
  final ValueChanged<String> onQuery;
  final VoidCallback onToggle;
  final VoidCallback onReset;
  final ValueChanged<String> onStatus;
  final ValueChanged<String> onCategory;

  Widget _chip(String key, String label, bool selected, VoidCallback onTap) => Padding(
    padding: const EdgeInsets.only(right: ZSpace.xs),
    child: ChoiceChip(key: Key(key), label: Text(label), selected: selected, onSelected: (_) => onTap()),
  );

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        V2SearchRow(
          search: TextField(
            key: const Key('cat-search'),
            controller: search,
            onChanged: onQuery,
            decoration: InputDecoration(hintText: s['catSearchHint'], prefixIcon: const Icon(Icons.search), isDense: true),
          ),
          toggleKey: const Key('cat-filters-toggle'),
          open: open,
          onToggle: onToggle,
          filtered: categoryId.isNotEmpty || status != 'all',
          trailing: [
            if (hasFilters)
              IconButton(key: const Key('cat-reset'), tooltip: s['catReset'], onPressed: onReset, icon: const Icon(Icons.filter_alt_off_outlined)),
          ],
        ),
        if (open)
          V2MorePanel(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: ZSpace.md),
                child: Wrap(
                  runSpacing: ZSpace.xs,
                  children: [
                    _chip('cat-status-all', s['catAllStatuses'], status == 'all', () => onStatus('all')),
                    _chip('cat-status-active', s['catStPublished'], status == 'active', () => onStatus('active')),
                    _chip('cat-status-hidden', s['catStHidden'], status == 'hidden', () => onStatus('hidden')),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.xs, ZSpace.md, ZSpace.xs),
                child: Wrap(
                  runSpacing: ZSpace.xs,
                  children: [
                    _chip('cat-category-all', s['catAllCategories'], categoryId.isEmpty, () => onCategory('')),
                    for (final e in categories.entries) _chip('cat-category-${e.key}', e.value, categoryId == e.key, () => onCategory(e.key)),
                  ],
                ),
              ),
            ],
          ),
      ],
    );
  }
}

/// Export, refresh and «add service»; a null callback hides (or for refresh disables) its action.
List<Widget> catalogActions(BuildContext context, {required VoidCallback? onExport, required VoidCallback? onRefresh, required VoidCallback? onAdd}) {
  final compact = isCompactWidth(context);
  final s = Strings.of(context);
  return [
    if (!compact && onExport != null)
      Padding(
        padding: const EdgeInsets.only(right: ZSpace.sm),
        child: OutlinedButton.icon(
          key: const Key('cat-export'),
          style: outlineButton(context),
          onPressed: onExport,
          icon: const Icon(Icons.download_outlined),
          label: Text(Loc.of(context)['gapExportCsv']),
        ),
      ),
    IconButton(key: const Key('cat-refresh'), tooltip: s['refresh'], onPressed: onRefresh, icon: const Icon(Icons.refresh)),
    if (onAdd != null && !compact)
      FilledButton.icon(
        key: const Key('cat-add-service'),
        style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(0, 48))),
        onPressed: onAdd,
        icon: const Icon(Icons.add),
        label: Text(Loc.of(context)['seAdd']),
      )
    else if (onAdd != null)
      IconButton.filled(key: const Key('cat-add-service'), tooltip: Loc.of(context)['seAdd'], onPressed: onAdd, icon: const Icon(Icons.add)),
  ];
}

/// Whole tenge with thousands grouped by spaces.
String catalogMoney(int v) {
  final digits = v.abs().toString();
  final buf = StringBuffer(v < 0 ? '-' : '');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write(' ');
    buf.write(digits[i]);
  }
  return buf.toString();
}

/// The featured switch of a phone card.
class CatalogFeaturedStar extends StatelessWidget {
  const CatalogFeaturedStar({super.key, required this.service, required this.onPressed});
  final CatalogService service;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return IconButton(
      key: Key('service-featured-${service.id}'),
      tooltip: Strings.of(context)['catFeatured'],
      onPressed: onPressed,
      icon: Icon(service.featured ? Icons.star : Icons.star_border, size: 20, color: service.featured ? z.warningFg : z.inkMuted),
    );
  }
}
