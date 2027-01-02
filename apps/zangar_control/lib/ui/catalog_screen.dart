import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../admin/access.dart';
import '../admin/access_scope.dart';
import '../catalog/catalog_api.dart';
import '../catalog/service_editor_api.dart';
import '../partners/partners_api.dart';
import 'catalog/catalog_categories_view.dart';
import 'catalog/catalog_cities.dart';
import 'catalog/catalog_services_view.dart';
import 'catalog/catalog_v31.dart';
import 'people_v31.dart';
import 'catalog_category_form.dart';
import 'catalog_service_cards.dart';
import 'catalog_service_facts.dart';
import 'csv.dart';
import 'export_csv.dart' if (dart.library.js_interop) 'export_csv_web.dart';
import 'localization/loc.dart';
import 'service_editor/service_editor_route.dart';
import 'wired/derive.dart';
import '../shell/unsaved_guard.dart';
import 'section_layout.dart';
import 'phone_queue.dart' show phoneQueue;
import '../shell/shell_layout.dart';
import 'strings.dart';

/// Catalog section (slots 049-053, 058), frames 127:246659/246747/250814: services
/// with filters, featured flag and publish switch, categories, city coverage.
/// Not faked: service image management, subcategories/packages (no backend contract).
class CatalogScreen extends StatefulWidget {
  const CatalogScreen({super.key, required this.catalog, this.editor, this.partners, this.access});
  final CatalogApi catalog;

  /// Service editor (slots 054/055/060). Derived from the HTTP catalog client when not injected.
  final ServiceEditorApi? editor;
  final PartnersApi? partners;
  final ControlAccess? access;

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  int _segment = 0; // 0 services, 1 categories, 2 cities
  Future<List<CityRow>>? _citiesFuture;
  List<CatalogService>? _services;
  List<Category> _categories = const [];
  Map<String, CityAdminRow> _cityBySlug = const {};
  Object? _error;
  bool _loading = true;
  bool _filtersOpen = false;
  String _query = '';
  String _categoryId = ''; // '' = all
  String _status = 'all'; // all | active | hidden
  final _search = TextEditingController();
  final _busy = <String>{};
  String _city = ''; // '' = all
  String _company = ''; // '' = all
  String? _selectedService;

  /// The category shown in the desktop panel: its id, '' for a new one, null for the first of the list.
  String? _editing;
  bool _categoryDirty = false;
  static final _drafts = Expando<PanelDraft>();

  /// A context below the V3.1 theme, for the builders of this state.
  BuildContext? _themed;
  ZV31 get _z => ZV31.of(_themed!);
  late final ServiceEditorApi? _editor = widget.editor ?? deriveServiceEditor(widget.catalog);

  Future<void> _openEditor(String? serviceId) async {
    final saved = await openServiceEditor(
      context,
      api: _editor!,
      catalog: widget.catalog,
      partners: widget.partners ?? derivePartners(widget.catalog),
      serviceId: serviceId,
      editable: ControlAccess.canEditCatalog(widget.access),
    );
    if (saved == true && mounted) _load();
  }

  @override
  void initState() {
    super.initState();
    final draft = _drafts[widget.catalog];
    if (draft != null) {
      _editing = draft.id;
      _categoryDirty = true;
    }
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final services = await widget.catalog.services();
      List<Category> categories = const [];
      try {
        categories = await widget.catalog.categories();
      } catch (_) {
        categories = const [];
      }
      try {
        _cityBySlug = {for (final c in await widget.catalog.adminCities()) c.slug: c};
      } catch (_) {
        _cityBySlug = const {}; // the city code is shown instead
      }
      if (!mounted) return;
      setState(() {
        _services = services;
        _categories = categories;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _toggleActive(CatalogService c) async {
    final s = Strings.of(context);
    setState(() => _busy.add(c.id));
    try {
      final r = await widget.catalog.setServiceActive(c.id, !c.active);
      if (mounted) setState(() => _services = r);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['dirActionFailed'])));
    } finally {
      if (mounted) setState(() => _busy.remove(c.id));
    }
  }

  Future<void> _toggleFeatured(CatalogService c) async {
    final s = Strings.of(context);
    setState(() => _busy.add(c.id));
    try {
      final r = await widget.catalog.setServiceFeatured(c.id, !c.featured);
      if (mounted) setState(() => _services = r);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['dirActionFailed'])));
    } finally {
      if (mounted) setState(() => _busy.remove(c.id));
    }
  }

  String? _categoryTitle(String? id, String lang) {
    for (final c in _categories) {
      if (c.id == id) return c.title(lang);
    }
    return null;
  }

  String _cityName(String slug, String lang) => _cityBySlug[slug]?.name(lang) ?? slug;

  bool _matches(Strings s, CatalogService c) {
    if (_status == 'active' && !c.active) return false;
    if (_status == 'hidden' && c.active) return false;
    if (_categoryId.isNotEmpty && c.categoryId != _categoryId) return false;
    if (_city.isNotEmpty && c.city != _city) return false;
    if (_company.isNotEmpty && c.partnerName != _company) return false;
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    final hay = '${c.title} ${c.partnerName} ${c.city} ${_cityName(c.city, s.lang)} ${_categoryTitle(c.categoryId, s.lang) ?? ''}'.toLowerCase();
    return hay.contains(q);
  }

  /// The filtered services as CSV: a download on web, the clipboard elsewhere (no file saver is bundled).
  Future<void> _export() async {
    final s = Loc.of(context);
    final rows = [
      csvLine(['id', 'title', 'partner', 'city', 'category', 'priceFromTenge', 'published', 'createdAt']),
      for (final c in _services ?? const <CatalogService>[])
        if (_matches(s.base, c))
          csvLine([c.id, c.title, c.partnerName, c.city, _categoryTitle(c.categoryId, s.lang), c.priceFrom, c.active, c.createdAt?.toIso8601String()]),
    ];
    await exportCsv(rows.join('\r\n'), filename: 'zangar-control-services.csv');
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['gapExported'])));
  }

  void _resetFilters() {
    _search.clear();
    setState(() {
      _query = '';
      _categoryId = '';
      _status = 'all';
      _city = '';
      _company = '';
    });
  }

  @override
  Widget build(BuildContext context) => PeopleTheme(builder: _page);

  Widget _page(BuildContext context) {
    final s = Strings.of(context);
    AccessScope.maybeOf(context); // rebuild when the operator's permissions arrive
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, bounds) {
          _themed = context;
          final framed = isFramed(context, bounds.maxWidth);
          // The phone frame (9615:422230) has no categories chip.
          final phone = !framed && phoneQueue(context);
          final body = _segment == 1 && !phone
              ? _categoriesTab(s, framed)
              : _segment == 2
              ? _citiesTab(s, leading: framed ? _tabs(s) : null)
              : _servicesTab(s, framed);
          if (framed) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // By city, the chips share their row with the matrix search.
                  if (_segment != 2) ...[_frameHeader(s), const SizedBox(height: 12)],
                  Expanded(child: body),
                ],
              ),
            );
          }
          if (phone) return _phonePage(s, body);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeader(title: s['catTitle'], subtitle: s['catSubtitle'], actions: _actions(s)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: ZSpace.md),
                child: _tabs(s),
              ),
              Expanded(child: body),
            ],
          );
        },
      ),
    );
  }

  /// Chips, the add button and flat rows. The shell names the section.
  Widget _phonePage(Strings s, Widget body) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (!ShellTitle.above(context)) SectionHeader(title: s['catTitle'], subtitle: s['catSubtitle']),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
        child: Wrap(
          spacing: 8,
          children: [
            V31Chip(key: const Key('cat-seg-services'), label: s['dirServices'], selected: _segment != 2, onTap: () => setState(() => _segment = 0)),
            V31Chip(
              key: const Key('cat-seg-cities'),
              label: catText(_themed!, 'citiesTab'),
              selected: _segment == 2,
              onTap: () => setState(() => _segment = 2),
            ),
          ],
        ),
      ),
      if (_segment != 2 && _editor != null && ControlAccess.canEditCatalog(widget.access))
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
          child: FilledButton.icon(
            key: const Key('cat-add-service'),
            style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(48, 48))),
            onPressed: () => _openEditor(null),
            icon: const Icon(Icons.add),
            label: Text(Loc.of(context)['seAdd']),
          ),
        ),
      Expanded(child: body),
    ],
  );

  Widget _tabs(Strings s) => Wrap(
    spacing: 8,
    children: [
      for (final (i, key, label) in [
        (0, 'cat-seg-services', s['dirServices']),
        (1, 'cat-seg-categories', s['dirCategories']),
        (2, 'cat-seg-cities', s['catCitiesTab']),
      ])
        V31Chip(key: Key(key), label: label, selected: _segment == i, onTap: () => setState(() => _segment = i)),
    ],
  );

  List<Widget> _actions(Strings s) => catalogActions(
    _themed!,
    onExport: _services?.isNotEmpty ?? false ? _export : null,
    onRefresh: _loading ? null : _load,
    onAdd: _editor != null && ControlAccess.canEditCatalog(widget.access) ? () => _openEditor(null) : null,
  );

  /// Desktop: the section chips on the left, filters and actions on the right.
  Widget _frameHeader(Strings s) {
    final services = _services ?? const <CatalogService>[];
    final right = <Widget>[
      if (_segment == 0) ...[
        ...catalogFilterChips(
          _themed!,
          cities: {for (final c in services) c.city: _cityName(c.city, s.lang)},
          companies: {for (final c in services) c.partnerName: c.partnerName},
          categories: {for (final c in _categories) c.id: c.title(s.lang)},
          city: _city,
          company: _company,
          categoryId: _categoryId,
          status: _status,
          onCity: (v) => setState(() => _city = v),
          onCompany: (v) => setState(() => _company = v),
          onCategory: (v) => setState(() => _categoryId = v),
          onStatus: (v) => setState(() => _status = v),
        ),
        if (_hasFilters)
          IconButton(key: const Key('cat-reset'), tooltip: s['catReset'], onPressed: _resetFilters, icon: const Icon(Icons.filter_alt_off_outlined)),
        Row(mainAxisSize: MainAxisSize.min, children: _actions(s)),
      ],
      if (_segment == 1 && ControlAccess.canEditCatalog(widget.access))
        FilledButton.icon(
          key: const Key('category-add'),
          style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(0, 48))),
          onPressed: () => _selectCategory(''),
          icon: const Icon(Icons.add),
          label: Text(catText(context, 'newCategory')),
        ),
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _tabs(s),
        const SizedBox(width: 12),
        Expanded(
          child: Wrap(alignment: WrapAlignment.end, crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, children: right),
        ),
      ],
    );
  }

  bool get _hasFilters => _query.isNotEmpty || _categoryId.isNotEmpty || _status != 'all' || _city.isNotEmpty || _company.isNotEmpty;

  Widget _servicesTab(Strings s, bool framed) {
    final all = _services;
    if (_loading && all == null) {
      return ListView(
        padding: EdgeInsets.all(framed ? 0 : ZSpace.md),
        children: [ZV31Skeleton(label: s['catTitle'], hero: false)],
      );
    }
    if (_error != null && all == null) {
      return SingleChildScrollView(
        child: ZV31State.error(key: const Key('cat-failed'), title: s['dirFailed'], action: s['retry'], onAction: _load),
      );
    }
    final items = [
      for (final c in all ?? const <CatalogService>[])
        if (_matches(s, c)) c,
    ];
    final empty = SingleChildScrollView(
      child: ZV31State.empty(key: const Key('cat-services-empty'), title: s['dirServicesEmpty']),
    );
    final shown = Text(
      '${s['ordersShown']}: ${items.length}',
      key: const Key('cat-services-shown'),
      style: ZV31Text.caption.copyWith(color: _z.inkMuted),
    );
    if (framed) {
      final selected = items.where((c) => c.id == _selectedService).firstOrNull ?? items.firstOrNull;
      return CatalogServicesDesktop(
        search: _searchField(s),
        items: items,
        selected: selected,
        empty: empty,
        shown: shown,
        onRefresh: _load,
        categoryTitle: (id) => _categoryTitle(id, s.lang),
        cityName: (slug) => _cityName(slug, s.lang),
        price: catalogMoney,
        busy: _busy,
        editable: ControlAccess.canEditCatalog(widget.access),
        hasEditor: _editor != null,
        onSelect: (c) => setState(() => _selectedService = c.id),
        onOpen: _showService,
        onToggleActive: _toggleActive,
        onToggleFeatured: _toggleFeatured,
      );
    }
    if (phoneQueue(context)) {
      if (items.isEmpty) return empty;
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          key: const Key('cat-services-list'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 16),
          children: [
            for (final c in items)
              CatalogServiceRow(
                key: Key('service-${c.id}'),
                service: c,
                under: '${s['catFrom']} ${catalogMoney(c.priceFrom)} ₸ · ${c.partnerName} · ${_cityName(c.city, s.lang)}',
                status: c.active ? s['catStPublished'] : s['catStHidden'],
                onTap: () => _showService(c),
              ),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CatalogMobileToolbar(
          search: _search,
          open: _filtersOpen,
          hasFilters: _hasFilters,
          status: _status,
          categoryId: _categoryId,
          categories: {for (final c in _categories) c.id: c.title(s.lang)},
          onQuery: (v) => setState(() => _query = v),
          onToggle: () => setState(() => _filtersOpen = !_filtersOpen),
          onReset: _resetFilters,
          onStatus: (v) => setState(() => _status = v),
          onCategory: (v) => setState(() => _categoryId = v),
        ),
        Expanded(
          child: items.isEmpty
              ? empty
              : RefreshIndicator(
                  onRefresh: _load,
                  child: CatalogServiceCards(
                    items: items,
                    footer: shown,
                    categoryTitle: (id) => _categoryTitle(id, s.lang),
                    price: catalogMoney,
                    busy: _busy,
                    cityName: (slug) => _cityName(slug, s.lang),
                    canPublish: ControlAccess.canEditCatalog(widget.access),
                    onOpen: _showService,
                    onToggleActive: _toggleActive,
                    featuredButton: (c) => !ControlAccess.canEditCatalog(widget.access)
                        ? const SizedBox.shrink()
                        : CatalogFeaturedStar(service: c, onPressed: _busy.contains(c.id) ? null : () => _toggleFeatured(c)),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _searchField(Strings s) =>
      PSearch(key: const Key('cat-search'), controller: _search, hint: s['catSearchHint'], onChanged: (v) => setState(() => _query = v));

  Future<void> _showService(CatalogService c) async {
    if (_editor != null) return _openEditor(c.id);
    await showServiceFacts(context, c, categoryTitle: (id) => _categoryTitle(id, Strings.of(context).lang), money: catalogMoney);
  }

  Widget _citiesTab(Strings s, {Widget? leading}) => CatalogCitiesTab(
    leading: leading,
    future: _citiesFuture ??= widget.catalog.cities(s.lang),
    categories: _categories,
    services: _services ?? const [],
    onRetry: () => setState(() {
      _citiesFuture = null;
    }),
  );

  Future<void> _selectCategory(String id) async {
    if (id == _editing) return;
    if (_categoryDirty && await confirmDiscard(context) != true) return;
    if (!mounted) return;
    _drafts[widget.catalog] = null;
    setState(() {
      _categoryDirty = false;
      _editing = id;
    });
  }

  Widget _categoriesTab(Strings s, bool framed) {
    final editable = ControlAccess.canEditCatalog(widget.access);
    final states = _loading && _categories.isEmpty
        ? ZV31Skeleton(label: s['dirCategories'], hero: false)
        : _categories.isEmpty
        ? ZV31State.empty(key: const Key('cat-categories-empty'), title: s['dirCategoriesEmpty'])
        : null;
    if (framed) {
      final selected = _editing == '' ? null : _categories.where((c) => c.id == _editing).firstOrNull ?? _categories.firstOrNull;
      final panel = editable && (selected != null || _editing == '');
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              key: const Key('categories-list'),
              children: [
                states ??
                    CatalogCategoriesTable(
                      categories: _categories,
                      selectedId: editable ? selected?.id : null,
                      onTap: editable ? (c) => _selectCategory(c.id) : null,
                    ),
              ],
            ),
          ),
          if (panel) ...[const SizedBox(width: 16), _categoryPanel(selected)],
        ],
      );
    }
    return ListView(
      key: const Key('categories-list'),
      padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, ZSpace.md),
      children: [
        if (editable)
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              key: const Key('category-add'),
              onPressed: () => _editCategory(null),
              icon: const Icon(Icons.add),
              label: Text(s['categoryAdd']),
            ),
          ),
        const SizedBox(height: ZSpace.sm),
        if (states != null) states else for (final c in _categories) CatalogCategoryCard(category: c, onTap: editable ? () => _editCategory(c) : null),
      ],
    );
  }

  Widget _categoryPanel(Category? category) {
    final id = category?.id ?? '';
    final draft = _drafts[widget.catalog];
    return CatalogCategoryPanel(
      api: widget.catalog,
      category: category,
      draft: draft?.id == id ? draft!.values : null,
      onDraft: (values) {
        _categoryDirty = values != null;
        _drafts[widget.catalog] = values == null ? null : PanelDraft(id, values);
        // Keep the edited row fixed: without an explicit choice it is the first of the list.
        if (values != null) _editing = id;
      },
      onSaved: (saved) async {
        _categoryDirty = false;
        _drafts[widget.catalog] = null;
        try {
          final categories = await widget.catalog.categories();
          if (mounted) {
            setState(() {
              _categories = categories;
              _editing = saved.id;
            });
          }
        } catch (_) {}
      },
    );
  }

  Future<void> _editCategory(Category? c) async {
    final saved = await showCategoryForm(context, widget.catalog, c);
    if (saved == true && mounted) {
      try {
        _categories = await widget.catalog.categories();
        if (mounted) setState(() {});
      } catch (_) {}
    }
  }
}
