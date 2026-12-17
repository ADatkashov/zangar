import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../catalog/catalog_api.dart';
import 'strings.dart';

/// Catalog section (slots 049-053, 058) per ref-106: services table with
/// search/category/status filters, featured flag and publish switch, plus the
/// categories list with create/edit on the existing category contract.
/// Not faked: "add service" (partners create offers — slot 054 stays blocked
/// in the matrix), service image management, subcategories/packages tabs
/// (no backend contract), import/export.
class CatalogScreen extends StatefulWidget {
  const CatalogScreen({super.key, required this.catalog});
  final CatalogApi catalog;

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  int _segment = 0; // 0 services, 1 categories, 2 cities
  Future<List<CityRow>>? _citiesFuture;
  List<CatalogService>? _services;
  List<Category> _categories = const [];
  Object? _error;
  bool _loading = true;
  String _query = '';
  String _categoryId = ''; // '' = all
  String _status = 'all'; // all | active | hidden
  final _search = TextEditingController();
  final _busy = <String>{};

  @override
  void initState() {
    super.initState();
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

  bool _matches(Strings s, CatalogService c) {
    if (_status == 'active' && !c.active) return false;
    if (_status == 'hidden' && c.active) return false;
    if (_categoryId.isNotEmpty && c.categoryId != _categoryId) return false;
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    final hay = '${c.title} ${c.partnerName} ${c.city} ${_categoryTitle(c.categoryId, s.lang) ?? ''}'.toLowerCase();
    return hay.contains(q);
  }

  void _resetFilters() {
    _search.clear();
    setState(() {
      _query = '';
      _categoryId = '';
      _status = 'all';
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s['catTitle'], maxLines: 1, overflow: TextOverflow.ellipsis, style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                      Text(s['catSubtitle'], maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodyMedium?.copyWith(color: z.muted)),
                    ],
                  ),
                ),
                IconButton(
                  key: const Key('cat-refresh'),
                  tooltip: s['refresh'],
                  onPressed: _loading ? null : _load,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: ZSpace.md),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _tab('cat-seg-services', s['dirServices'], _segment == 0, () => setState(() => _segment = 0)),
                _tab('cat-seg-categories', s['dirCategories'], _segment == 1, () => setState(() => _segment = 1)),
                _tab('cat-seg-cities', s['catCitiesTab'], _segment == 2, () => setState(() => _segment = 2)),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _segment == 1
                ? _categoriesTab(s)
                : _segment == 2
                ? _citiesTab(s)
                : _servicesTab(s),
          ),
        ],
      ),
    );
  }

  Widget _tab(String key, String label, bool selected, VoidCallback onTap) {
    final t = Theme.of(context).textTheme;
    const violet = Color(0xFF7939E4);
    return InkWell(
      key: Key(key),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm, vertical: 10),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: selected ? violet : Colors.transparent, width: 2),
          ),
        ),
        child: Text(
          label,
          style: t.titleSmall?.copyWith(
            color: selected ? violet : ZangarColors.of(context).muted,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _chip(String key, String label, bool selected, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(right: ZSpace.xs),
      child: ChoiceChip(key: Key(key), label: Text(label), selected: selected, onSelected: (_) => onTap()),
    );
  }

  Widget _servicesTab(Strings s) {
    final all = _services;
    if (_loading && all == null) {
      return ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          for (var i = 0; i < 3; i++)
            const Padding(padding: EdgeInsets.only(bottom: ZSpace.md), child: ZSkeleton(height: 64)),
        ],
      );
    }
    if (_error != null && all == null) {
      return ZStateView(
        key: const Key('cat-failed'),
        icon: Icons.cloud_off_outlined,
        title: s['dirFailed'],
        actionLabel: s['retry'],
        onAction: _load,
      );
    }
    final items = [for (final c in all ?? const <CatalogService>[]) if (_matches(s, c)) c];
    final hasFilters = _query.isNotEmpty || _categoryId.isNotEmpty || _status != 'all';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, ZSpace.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const Key('cat-search'),
                controller: _search,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(hintText: s['catSearchHint'], prefixIcon: const Icon(Icons.search), isDense: true),
              ),
              const SizedBox(height: ZSpace.xs),
              Row(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _chip('cat-status-all', s['catAllStatuses'], _status == 'all', () => setState(() => _status = 'all')),
                          _chip('cat-status-active', s['catStPublished'], _status == 'active', () => setState(() => _status = 'active')),
                          _chip('cat-status-hidden', s['catStHidden'], _status == 'hidden', () => setState(() => _status = 'hidden')),
                        ],
                      ),
                    ),
                  ),
                  TextButton.icon(
                    key: const Key('cat-reset'),
                    onPressed: hasFilters ? _resetFilters : null,
                    icon: const Icon(Icons.restart_alt),
                    label: Text(s['catReset']),
                  ),
                ],
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _chip('cat-category-all', s['catAllCategories'], _categoryId.isEmpty, () => setState(() => _categoryId = '')),
                    for (final c in _categories)
                      _chip('cat-category-${c.id}', c.title(s.lang), _categoryId == c.id, () => setState(() => _categoryId = c.id)),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: items.isEmpty
              ? ZEmptyState(key: const Key('cat-services-empty'), title: s['dirServicesEmpty'])
              : RefreshIndicator(
                  onRefresh: _load,
                  child: LayoutBuilder(
                    builder: (context, bounds) {
                      final wide = bounds.maxWidth >= 700 && MediaQuery.textScalerOf(context).scale(16) <= 20;
                      return wide ? _table(s, items) : _cards(s, items);
                    },
                  ),
                ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.sm),
          child: Text('${s['ordersShown']}: ${items.length}', key: const Key('cat-services-shown'), style: Theme.of(context).textTheme.bodySmall),
        ),
      ],
    );
  }

  Future<void> _showService(CatalogService c) async {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    Widget fact(String label, String value) => Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            children: [
              Expanded(child: Text(label, style: t.bodyMedium?.copyWith(color: z.muted))),
              Flexible(child: Text(value, style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600), textAlign: TextAlign.end)),
            ],
          ),
        );
    await showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(s['catServiceFacts']),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(c.title, style: t.titleMedium),
              const SizedBox(height: ZSpace.sm),
              fact(s['spThCompany'], c.partnerName),
              fact(s['bizThCity'], c.city),
              fact(s['catThCategory'], _categoryTitle(c.categoryId, s.lang) ?? '—'),
              fact(s['catThPrice'], '${s['catFrom']} ${_money(c.priceFrom)} ₸'),
              fact(s['catThStatus'], c.active ? s['catStPublished'] : s['catStHidden']),
              if (c.featured) fact(s['catFeatured'], '★'),
              if (c.createdAt != null) fact(s['catThCreated'], formatWhen(s.lang, c.createdAt!)),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(s['close'])),
        ],
      ),
    );
  }

  Widget _featuredButton(Strings s, CatalogService c) {
    return IconButton(
      key: Key('service-featured-${c.id}'),
      tooltip: s['catFeatured'],
      onPressed: _busy.contains(c.id) ? null : () => _toggleFeatured(c),
      icon: Icon(
        c.featured ? Icons.star : Icons.star_border,
        size: 20,
        color: c.featured ? const Color(0xFFF59E0B) : ZangarColors.of(context).muted,
      ),
    );
  }

  Widget _cards(Strings s, List<CatalogService> items) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return ListView.separated(
      key: const Key('cat-services-list'),
      padding: const EdgeInsets.all(ZSpace.md),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: ZSpace.md),
      itemBuilder: (context, i) {
        final c = items[i];
        final cat = _categoryTitle(c.categoryId, s.lang);
        return ZCard(
          key: Key('service-${c.id}'),
          onTap: () => _showService(c),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: const Color(0xFF7939E4).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.handyman_outlined, size: 21, color: Color(0xFF7939E4)),
                  ),
                  const SizedBox(width: ZSpace.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(c.title, style: t.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                        Text(
                          '${c.partnerName} · ${c.city} · ${s['catFrom']} ${_money(c.priceFrom)} ₸',
                          style: t.bodySmall?.copyWith(color: z.muted),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: ZSpace.xs),
              if (cat != null)
                Text(cat, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodySmall?.copyWith(color: z.muted)),
              Align(
                alignment: Alignment.centerRight,
                child: ZStatusBadge(
                  kind: c.active ? ZStatusKind.success : ZStatusKind.declined,
                  label: c.active ? s['catStPublished'] : s['catStHidden'],
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _featuredButton(s, c),
                    Switch(
                      key: Key('service-switch-${c.id}'),
                      value: c.active,
                      onChanged: _busy.contains(c.id) ? null : (_) => _toggleActive(c),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _table(Strings s, List<CatalogService> items) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    Widget head(String text, int flex) => Expanded(
          flex: flex,
          child: Text(text, style: theme.textTheme.bodySmall?.copyWith(color: colors.muted, fontWeight: FontWeight.w600)),
        );
    Widget cell(String text, int flex, {FontWeight? weight}) => Expanded(
          flex: flex,
          child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: weight)),
        );
    return ListView(
      key: const Key('cat-services-table'),
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm, vertical: ZSpace.sm),
          child: Row(
            children: [
              head(s['catThService'], 28),
              head(s['catThCategory'], 18),
              head(s['catThPrice'], 14),
              head(s['catThStatus'], 18),
              head(s['catThCreated'], 15),
              Expanded(flex: 14, child: Text('', style: theme.textTheme.bodySmall)),
            ],
          ),
        ),
        const Divider(height: 1),
        for (final c in items)
          InkWell(
            key: Key('service-${c.id}'),
            onTap: () => _showService(c),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm, vertical: 8),
              child: Row(
              children: [
                Expanded(
                  flex: 28,
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: const Color(0xFF7939E4).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.handyman_outlined, size: 19, color: Color(0xFF7939E4)),
                      ),
                      const SizedBox(width: ZSpace.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(c.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium),
                            Text(
                              '${c.partnerName} · ${c.city}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  flex: 18,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFF7939E4).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        _categoryTitle(c.categoryId, s.lang) ?? '—',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(color: const Color(0xFF7939E4), fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ),
                cell('${s['catFrom']} ${_money(c.priceFrom)} ₸', 14, weight: FontWeight.w600),
                Expanded(
                  flex: 18,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: ZStatusBadge(
                      kind: c.active ? ZStatusKind.success : ZStatusKind.declined,
                      label: c.active ? s['catStPublished'] : s['catStHidden'],
                    ),
                  ),
                ),
                cell(c.createdAt == null ? '—' : formatWhen(s.lang, c.createdAt!), 15),
                Expanded(
                  flex: 14,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      _featuredButton(s, c),
                      Switch(
                        key: Key('service-switch-${c.id}'),
                        value: c.active,
                        onChanged: _busy.contains(c.id) ? null : (_) => _toggleActive(c),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            ),
          ),
        const Divider(height: 1),
      ],
    );
  }

  /// Cities availability (slot 059): active dictionary cities with live counts from
  /// the loaded control services list (capped server-side — counts are a lower bound).
  Widget _citiesTab(Strings s) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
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
          return ZStateView(
            key: const Key('cat-cities-failed'),
            icon: Icons.cloud_off_outlined,
            title: s['dirFailed'],
            actionLabel: s['retry'],
            onAction: () => setState(() => _citiesFuture = null),
          );
        }
        final cities = snapshot.data ?? const <CityRow>[];
        if (cities.isEmpty) {
          return ZEmptyState(key: const Key('cat-cities-empty'), title: s['catCitiesEmpty']);
        }
        final services = _services ?? const <CatalogService>[];
        int activeIn(String slug) => services.where((c) => c.city == slug && c.active).length;
        int partnersIn(String slug) => services.where((c) => c.city == slug).map((c) => c.partnerName).toSet().length;
        return ListView(
          key: const Key('cat-cities-list'),
          padding: const EdgeInsets.all(ZSpace.md),
          children: [
            for (final city in cities)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ZCard(
                  key: Key('cat-city-${city.slug}'),
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: const Color(0xFF7939E4).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.location_city_outlined, size: 19, color: Color(0xFF7939E4)),
                      ),
                      const SizedBox(width: ZSpace.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(city.name, style: t.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                            Text(
                              '${city.slug} · ${s['catCityServices']}: ${activeIn(city.slug)} · ${s['catCityPartners']}: ${partnersIn(city.slug)}',
                              style: t.bodySmall?.copyWith(color: z.muted),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _categoriesTab(Strings s) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('category-add'),
        onPressed: () => _editCategory(null),
        icon: const Icon(Icons.add),
        label: Text(s['categoryAdd']),
      ),
      body: ListView(
        key: const Key('categories-list'),
        padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 96),
        children: [
          if (_loading && _categories.isEmpty)
            for (var i = 0; i < 3; i++)
              const Padding(padding: EdgeInsets.only(bottom: ZSpace.md), child: ZSkeleton(height: 64))
          else if (_categories.isEmpty)
            ZEmptyState(key: const Key('cat-categories-empty'), title: s['dirCategoriesEmpty'])
          else
            for (final c in _categories)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ZCard(
                  key: Key('category-${c.id}'),
                  onTap: () => _editCategory(c),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(c.title(s.lang), style: t.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                            Text(
                              '${c.titleRu} · ${c.titleKk} · ${c.titleEn}',
                              style: t.bodySmall?.copyWith(color: z.muted),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      if (!c.active) ZStatusBadge(kind: ZStatusKind.declined, label: s['categoryHidden']),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }

  Future<void> _editCategory(Category? c) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _CategorySheet(api: widget.catalog, category: c),
    );
    if (saved == true && mounted) {
      try {
        _categories = await widget.catalog.categories();
        if (mounted) setState(() {});
      } catch (_) {}
    }
  }
}

class _CategorySheet extends StatefulWidget {
  const _CategorySheet({required this.api, this.category});
  final CatalogApi api;
  final Category? category;

  @override
  State<_CategorySheet> createState() => _CategorySheetState();
}

class _CategorySheetState extends State<_CategorySheet> {
  late final _ru = TextEditingController(text: widget.category?.titleRu);
  late final _kk = TextEditingController(text: widget.category?.titleKk);
  late final _en = TextEditingController(text: widget.category?.titleEn);
  late final _sort = TextEditingController(text: '${widget.category?.sortOrder ?? 100}');
  late bool _active = widget.category?.active ?? true;
  bool _busy = false;
  bool _error = false;

  @override
  void dispose() {
    _sort.dispose();
    _ru.dispose();
    _kk.dispose();
    _en.dispose();
    super.dispose();
  }

  int? get _order {
    final value = int.tryParse(_sort.text.trim(), radix: 10);
    return value != null && value >= 0 && value <= 10000 ? value : null;
  }

  bool get _valid => _order != null && [_ru, _kk, _en].every((c) => c.text.trim().isNotEmpty && c.text.length <= 60);

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = false;
    });
    try {
      await widget.api.saveCategory(
        id: widget.category?.id,
        titleRu: _ru.text,
        titleKk: _kk.text,
        titleEn: _en.text,
        sortOrder: _order!,
        active: _active,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, MediaQuery.viewInsetsOf(context).bottom + ZSpace.md),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.category == null ? s['categoryAdd'] : s['categoryEdit'], style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: ZSpace.sm),
            TextField(key: const Key('cat-ru'), controller: _ru, maxLength: 60, onChanged: (_) => setState(() {}), decoration: InputDecoration(labelText: s['categoryRu'])),
            TextField(key: const Key('cat-kk'), controller: _kk, maxLength: 60, onChanged: (_) => setState(() {}), decoration: InputDecoration(labelText: s['categoryKk'])),
            TextField(key: const Key('cat-en'), controller: _en, maxLength: 60, onChanged: (_) => setState(() {}), decoration: InputDecoration(labelText: s['categoryEn'])),
            TextField(key: const Key('cat-sort'), controller: _sort, keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(labelText: s['mktSort'], errorText: _order == null ? "${s['wholeNumber']} (0–10000)" : null)),
            SwitchListTile(key: const Key('cat-active'), contentPadding: EdgeInsets.zero, title: Text(s['categoryShown']), value: _active, onChanged: (v) => setState(() => _active = v)),
            if (_error) Text(s['dirActionFailed'], key: const Key('cat-error'), style: TextStyle(color: ZangarColors.of(context).danger)),
            const SizedBox(height: ZSpace.sm),
            FilledButton(key: const Key('cat-save'), onPressed: _valid && !_busy ? _save : null, child: Text(s['save'])),
          ],
        ),
      ),
    );
  }
}
