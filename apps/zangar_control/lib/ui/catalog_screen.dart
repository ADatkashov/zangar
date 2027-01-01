import 'form_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import '../admin/access.dart';
import '../admin/access_scope.dart';
import '../catalog/catalog_api.dart';
import '../catalog/service_editor_api.dart';
import '../partners/partners_api.dart';
import 'catalog/catalog_cities.dart';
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
import 'strings.dart';
import 'v2_list.dart';

/// Catalog section (slots 049-053, 058) per ref-106: services table with
/// search/category/status filters, featured flag and publish switch, plus the
/// categories list with create/edit on the existing category contract.
/// Not faked: "add service" (partners create offers — slot 054 stays blocked
/// in the matrix), service image management, subcategories/packages tabs
/// (no backend contract), import/export.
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
    final saved = await openServiceEditor(context, api: _editor!, catalog: widget.catalog, partners: widget.partners ?? derivePartners(widget.catalog), serviceId: serviceId, editable: ControlAccess.canEditCatalog(widget.access));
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

  static String _money(int v) {
    final digits = v.abs().toString();
    final buf = StringBuffer(v < 0 ? '-' : '');
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buf.write(' ');
      buf.write(digits[i]);
    }
    return buf.toString();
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
          final body = _segment == 1
              ? _categoriesTab(s, framed)
              : _segment == 2
              ? _citiesTab(s)
              : _servicesTab(s, framed);
          if (framed) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _frameHeader(s),
                  const SizedBox(height: 12),
                  Expanded(child: body),
                ],
              ),
            );
          }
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

  List<Widget> _actions(Strings s) {
    final compact = isCompactWidth(context);
    final canAdd = _editor != null && ControlAccess.canEditCatalog(widget.access);
    return [
      if (!compact && (_services?.isNotEmpty ?? false))
        Padding(
          padding: const EdgeInsets.only(right: ZSpace.sm),
          child: OutlinedButton.icon(
            key: const Key('cat-export'),
            style: outlineButton(_themed!),
            onPressed: _export,
            icon: const Icon(Icons.download_outlined),
            label: Text(Loc.of(context)['gapExportCsv']),
          ),
        ),
      IconButton(
        key: const Key('cat-refresh'),
        tooltip: s['refresh'],
        onPressed: _loading ? null : _load,
        icon: const Icon(Icons.refresh),
      ),
      if (canAdd && !compact)
        FilledButton.icon(
          key: const Key('cat-add-service'),
          style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(0, 48))),
          onPressed: () => _openEditor(null),
          icon: const Icon(Icons.add),
          label: Text(Loc.of(context)['seAdd']),
        )
      else if (canAdd)
        IconButton.filled(
          key: const Key('cat-add-service'),
          tooltip: Loc.of(context)['seAdd'],
          onPressed: () => _openEditor(null),
          icon: const Icon(Icons.add),
        ),
    ];
  }

  /// Desktop: the section chips on the left, filters and actions on the right.
  Widget _frameHeader(Strings s) {
    final services = _services ?? const <CatalogService>[];
    final cities = {for (final c in services) c.city: _cityName(c.city, s.lang)};
    final companies = {for (final c in services) c.partnerName: c.partnerName};
    final right = <Widget>[
      if (_segment == 0) ...[
        PFilterChip(
          key: const Key('cat-filter-city'),
          label: catText(context, 'city'),
          value: cities.containsKey(_city) ? _city : '',
          neutral: '',
          options: {'': catText(context, 'allCities'), ...cities},
          onSelected: (v) => setState(() => _city = v),
        ),
        PFilterChip(
          key: const Key('cat-filter-company'),
          label: catText(context, 'company'),
          value: companies.containsKey(_company) ? _company : '',
          neutral: '',
          options: {'': catText(context, 'allCompanies'), ...companies},
          onSelected: (v) => setState(() => _company = v),
        ),
        PFilterChip(
          key: const Key('cat-filter-category'),
          label: catText(context, 'category'),
          value: _categoryId,
          neutral: '',
          options: {'': s['catAllCategories'], for (final c in _categories) c.id: c.title(s.lang)},
          onSelected: (v) => setState(() => _categoryId = v),
        ),
        PFilterChip(
          key: const Key('cat-filter-status'),
          label: catText(context, 'status'),
          value: _status,
          neutral: 'all',
          options: {'all': s['catAllStatuses'], 'active': s['catStPublished'], 'hidden': s['catStHidden']},
          onSelected: (v) => setState(() => _status = v),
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

  Widget _chip(String key, String label, bool selected, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(right: ZSpace.xs),
      child: ChoiceChip(key: Key(key), label: Text(label), selected: selected, onSelected: (_) => onTap()),
    );
  }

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
    final items = [for (final c in all ?? const <CatalogService>[]) if (_matches(s, c)) c];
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
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _searchField(s),
                const SizedBox(height: 12),
                Expanded(
                  child: items.isEmpty
                      ? empty
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: ListView(
                            key: const Key('cat-services-list'),
                            children: [_servicesTable(s, items, selected), const SizedBox(height: 8), shown],
                          ),
                        ),
                ),
              ],
            ),
          ),
          if (selected != null) ...[const SizedBox(width: 16), _servicePanel(s, selected)],
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ..._toolbar(s, _hasFilters),
        Expanded(
          child: items.isEmpty
              ? empty
              : RefreshIndicator(
                  onRefresh: _load,
                  child: CatalogServiceCards(
                    items: items,
                    categoryTitle: (id) => _categoryTitle(id, s.lang),
                    price: _money,
                    busy: _busy,
                    cityName: (slug) => _cityName(slug, s.lang),
                    canPublish: ControlAccess.canEditCatalog(widget.access),
                    onOpen: _showService,
                    onToggleActive: _toggleActive,
                    featuredButton: (c) => _featuredButton(s, c),
                  ),
                ),
        ),
        if (items.isNotEmpty)
          Padding(padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.sm), child: shown),
      ],
    );
  }

  Widget _searchField(Strings s) => PSearch(
    key: const Key('cat-search'),
    controller: _search,
    hint: s['catSearchHint'],
    onChanged: (v) => setState(() => _query = v),
  );

  Widget _servicesTable(Strings s, List<CatalogService> items, CatalogService? selected) {
    return V31Table(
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
            onTap: () => setState(() => _selectedService = c.id),
            cells: [
              V31Cell(
                c.title,
                strong: true,
                sub: [?_categoryTitle(c.categoryId, s.lang), if (c.featured) catText(context, 'featured')].join(' · '),
                subKey: Key('service-category-${c.id}'),
              ),
              V31Cell(c.partnerName),
              V31Cell(_cityName(c.city, s.lang)),
              V31Cell('${_money(c.priceFrom)} ₸'),
              PTag(tone: c.active ? PTone.success : PTone.neutral, label: catText(context, c.active ? 'active' : 'off')),
            ],
          ),
      ],
    );
  }

  /// The frame shows the service photo; the list contract carries none, so the panel has no picture.
  Widget _servicePanel(Strings s, CatalogService c) {
    final z = _z;
    final editable = ControlAccess.canEditCatalog(widget.access);
    final busy = _busy.contains(c.id);
    return V31Panel(
      key: const Key('cat-service-panel'),
      footer: OutlinedButton.icon(
        key: const Key('cat-open-editor'),
        style: outlineButton(_themed!),
        onPressed: () => _showService(c),
        icon: Icon(_editor != null ? Icons.edit_outlined : Icons.info_outline, size: 20),
        label: Text(catText(context, _editor != null ? 'openEditor' : 'about')),
      ),
      children: [
        Text(c.title, style: ZV31Text.title.copyWith(color: z.ink)),
        const SizedBox(height: 4),
        Text('${c.partnerName} · ${_cityName(c.city, s.lang)}', style: ZV31Text.caption.copyWith(color: z.inkMuted)),
        const SizedBox(height: 4),
        PLine(catText(context, 'category'), _categoryTitle(c.categoryId, s.lang) ?? '—'),
        PLine(catText(context, 'priceFrom'), '${_money(c.priceFrom)} ₸'),
        if (editable) ...[
          V31Toggle(
            label: catText(context, 'inCatalog'),
            value: c.active,
            switchKey: Key('service-switch-${c.id}'),
            onChanged: busy ? null : (_) => _toggleActive(c),
          ),
          V31Toggle(
            label: catText(context, 'featuredSwitch'),
            value: c.featured,
            switchKey: Key('service-featured-${c.id}'),
            onChanged: busy ? null : (_) => _toggleFeatured(c),
          ),
          Text(catText(context, 'liveNote'), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
        ] else
          PLine(catText(context, 'status'), catText(context, c.active ? 'active' : 'off')),
      ],
    );
  }

  /// Control Design V2: search, with status and category chips opened on demand.
  List<Widget> _toolbar(Strings s, bool hasFilters) {
    return [
      V2SearchRow(
        search: TextField(
          key: const Key('cat-search'),
          controller: _search,
          onChanged: (v) => setState(() => _query = v),
          decoration: InputDecoration(hintText: s['catSearchHint'], prefixIcon: const Icon(Icons.search), isDense: true),
        ),
        toggleKey: const Key('cat-filters-toggle'),
        open: _filtersOpen,
        onToggle: () => setState(() => _filtersOpen = !_filtersOpen),
        filtered: _categoryId.isNotEmpty || _status != 'all',
        trailing: [
          if (hasFilters)
            IconButton(key: const Key('cat-reset'), tooltip: s['catReset'], onPressed: _resetFilters, icon: const Icon(Icons.filter_alt_off_outlined)),
        ],
      ),
      if (_filtersOpen)
        V2MorePanel(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: ZSpace.md),
              child: Wrap(
                runSpacing: ZSpace.xs,
                children: [
                  _chip('cat-status-all', s['catAllStatuses'], _status == 'all', () => setState(() => _status = 'all')),
                  _chip('cat-status-active', s['catStPublished'], _status == 'active', () => setState(() => _status = 'active')),
                  _chip('cat-status-hidden', s['catStHidden'], _status == 'hidden', () => setState(() => _status = 'hidden')),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.xs, ZSpace.md, ZSpace.xs),
              child: Wrap(
                runSpacing: ZSpace.xs,
                children: [
                  _chip('cat-category-all', s['catAllCategories'], _categoryId.isEmpty, () => setState(() => _categoryId = '')),
                  for (final c in _categories)
                    _chip('cat-category-${c.id}', c.title(s.lang), _categoryId == c.id, () => setState(() => _categoryId = c.id)),
                ],
              ),
            ),
          ],
        ),
    ];
  }

  Future<void> _showService(CatalogService c) async {
    if (_editor != null) return _openEditor(c.id);
    await showServiceFacts(context, c, categoryTitle: (id) => _categoryTitle(id, Strings.of(context).lang), money: _money);
  }

  Widget _featuredButton(Strings s, CatalogService c) {
    return !ControlAccess.canEditCatalog(widget.access) ? const SizedBox.shrink() : IconButton(
      key: Key('service-featured-${c.id}'),
      tooltip: s['catFeatured'],
      onPressed: _busy.contains(c.id) ? null : () => _toggleFeatured(c),
      icon: Icon(
        c.featured ? Icons.star : Icons.star_border,
        size: 20,
        color: c.featured ? _z.warningFg : _z.inkMuted,
      ),
    );
  }

  /// Cities availability (slot 059): active dictionary cities with live counts from
  /// the loaded control services list (capped server-side — counts are a lower bound).
  Widget _citiesTab(Strings s) {
    _citiesFuture ??= widget.catalog.cities(s.lang);
    return FutureBuilder<List<CityRow>>(
      key: const Key('cat-cities-future'),
      future: _citiesFuture,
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
            child: ZV31State.error(
              key: const Key('cat-cities-failed'),
              title: s['dirFailed'],
              action: s['retry'],
              onAction: () => setState(() { _citiesFuture = null; }),
            ),
          );
        }
        final cities = snapshot.data ?? const <CityRow>[];
        if (cities.isEmpty) {
          return SingleChildScrollView(child: ZV31State.empty(key: const Key('cat-cities-empty'), title: s['catCitiesEmpty']));
        }
        return CatalogCitiesView(cities: cities, categories: _categories, services: _services ?? const []);
      },
    );
  }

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
      final selected = _editing == ''
          ? null
          : _categories.where((c) => c.id == _editing).firstOrNull ?? _categories.firstOrNull;
      final panel = editable && (selected != null || _editing == '');
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              key: const Key('categories-list'),
              children: [states ?? _categoriesTable(s, selected, editable)],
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
        if (states != null)
          states
        else
          for (final c in _categories)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: PCard(
                padding: EdgeInsets.zero,
                clip: true,
                child: InkWell(
                  key: Key('category-${c.id}'),
                  onTap: editable ? () => _editCategory(c) : null,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Expanded(child: V31Cell(c.title(s.lang), strong: true, sub: '${c.titleRu} · ${c.titleKk} · ${c.titleEn}')),
                        const SizedBox(width: 8),
                        PTag(tone: c.active ? PTone.success : PTone.neutral, label: catText(context, c.active ? 'active' : 'off')),
                      ],
                    ),
                  ),
                ),
              ),
            ),
      ],
    );
  }

  Widget _categoriesTable(Strings s, Category? selected, bool editable) => V31Table(
    columns: [
      V31Column(catText(context, 'order'), width: 90),
      V31Column(catText(context, 'nameRu'), flex: 11),
      V31Column(catText(context, 'nameKk'), flex: 9),
      V31Column(catText(context, 'nameEn'), flex: 8),
      V31Column(catText(context, 'status'), width: 140),
    ],
    rows: [
      for (final c in _categories)
        V31Row(
          key: Key('category-${c.id}'),
          selected: editable && c.id == selected?.id,
          onTap: editable ? () => _selectCategory(c.id) : null,
          cells: [
            V31Cell('${c.sortOrder}'),
            V31Cell(c.titleRu),
            V31Cell(c.titleKk),
            V31Cell(c.titleEn),
            PTag(tone: c.active ? PTone.success : PTone.neutral, label: catText(context, c.active ? 'active' : 'off')),
          ],
        ),
    ],
  );

  Widget _categoryPanel(Category? category) {
    final id = category?.id ?? '';
    final draft = _drafts[widget.catalog];
    return SizedBox(
      width: kCatalogPanelWidth,
      child: PCard(
        child: CategoryForm(
          key: ValueKey('category-form-$id'),
          api: widget.catalog,
          category: category,
          panel: true,
          services: category == null ? null : (_services ?? const []).where((v) => v.categoryId == category.id).length,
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
        ),
      ),
    );
  }

  Future<void> _editCategory(Category? c) async {
    final saved = await pushFormPage(context, CategoryForm(api: widget.catalog, category: c));
    if (saved == true && mounted) {
      try {
        _categories = await widget.catalog.categories();
        if (mounted) setState(() {});
      } catch (_) {}
    }
  }
}
