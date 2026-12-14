import 'biz_chrome.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'services_screen.dart' show ServiceFormScreen, formatPrice, showServicePublished;
import 'strings.dart';

/// Catalog categories of the company's offers. Counts are computed from the partner's own list:
/// the contract returns categories without an icon or a service count.
class ServiceCategoriesScreen extends StatefulWidget {
  const ServiceCategoriesScreen({super.key, required this.api});

  final ServicesApi api;

  @override
  State<ServiceCategoriesScreen> createState() => _ServiceCategoriesScreenState();
}

class _ServiceCategoriesScreenState extends State<ServiceCategoriesScreen> {
  List<ServiceCategory>? _categories;
  List<OfferService>? _offers;
  bool _failed = false;
  bool _loading = false;
  final _search = TextEditingController();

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
    if (_loading) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final (categories, offers) = await (widget.api.categories(), widget.api.list()).wait;
      if (!mounted) return;
      setState(() {
        _categories = categories;
        _offers = offers;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _open(String? categoryId, String title) async {
    if (_offers == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CategoryServicesScreen(api: widget.api, categoryId: categoryId, title: title),
      ),
    );
    if (mounted) await _load();
  }

  List<({String? id, String title})> _rows(Strings s) {
    final offers = _offers ?? const <OfferService>[];
    final query = _search.text.trim().toLowerCase();
    final rows = <({String? id, String title})>[
      for (final category in _categories ?? const <ServiceCategory>[]) (id: category.id, title: category.title(s.lang)),
      if (offers.any((offer) => offer.categoryId == null)) (id: null, title: s['svcNoCategoryGroup']),
    ];
    final visible = [for (final row in rows) if (query.isEmpty || row.title.toLowerCase().contains(query)) row];
    int count(String? id) => offers.where((offer) => offer.categoryId == id).length;
    visible.sort((a, b) {
      final byCount = count(b.id) - count(a.id);
      return byCount != 0 ? byCount : a.title.compareTo(b.title);
    });
    return visible;
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      appBar: BizAppBar(
        title: Text(s['svcCategories']),
        actions: [IconButton(key: const Key('refresh-categories'), tooltip: s['refresh'], onPressed: _loading ? null : _load, icon: const Icon(Icons.refresh))],
      ),
      body: _body(s),
    );
  }

  Widget _body(Strings s) {
    if (_failed && _categories == null) {
      return ZErrorState(key: const Key('categories-error'), title: s['svcCategoriesFailed'], message: s['loadFailedBody'], retryLabel: s['retry'], onRetry: _load);
    }
    if (_categories == null) return const Center(child: CircularProgressIndicator());
    final rows = _rows(s);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, 0),
          child: TextField(
            key: const Key('category-search'),
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(prefixIcon: const Icon(Icons.search), labelText: s['svcCategorySearch'], border: const OutlineInputBorder()),
          ),
        ),
        Expanded(
          child: rows.isEmpty
              ? ZEmptyState(key: const Key('categories-empty'), title: s['svcCategoriesEmptyTitle'], message: s['svcCategoriesEmptyBody'], actionLabel: s['refresh'], onAction: _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(ZSpace.md),
                    itemCount: rows.length,
                    separatorBuilder: (_, _) => const SizedBox(height: ZSpace.sm),
                    itemBuilder: (_, i) => _rowCard(s, rows[i]),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _rowCard(Strings s, ({String? id, String title}) row) {
    final offers = _offers ?? const <OfferService>[];
    final count = offers.where((offer) => offer.categoryId == row.id).length;
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    return ZCard(
      key: Key('category-${row.id ?? 'none'}'),
      onTap: () => _open(row.id, row.title),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: colors.primaryContainer, borderRadius: BorderRadius.circular(ZSpace.radius)),
            child: Icon(Icons.category_outlined, color: colors.onPrimaryContainer),
          ),
          const SizedBox(width: ZSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(row.title, style: theme.textTheme.titleMedium),
                const SizedBox(height: ZSpace.xs),
                Text(serviceCountText(s.lang, count), style: theme.textTheme.bodySmall?.copyWith(color: colors.muted)),
              ],
            ),
          ),
          const Icon(Icons.chevron_right),
        ],
      ),
    );
  }
}

/// The company's offers of one catalog category (or the offers without a category when [categoryId] is null).
class CategoryServicesScreen extends StatefulWidget {
  const CategoryServicesScreen({super.key, required this.api, required this.categoryId, required this.title});

  final ServicesApi api;
  final String? categoryId;
  final String title;

  @override
  State<CategoryServicesScreen> createState() => _CategoryServicesScreenState();
}

class _CategoryServicesScreenState extends State<CategoryServicesScreen> {
  List<OfferService>? _offers;
  bool _failed = false;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final all = await widget.api.list();
      if (!mounted) return;
      setState(() => _offers = [for (final offer in all) if (offer.categoryId == widget.categoryId) offer]);
    } catch (_) {
      if (!mounted) return;
      setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _edit([OfferService? offer]) async {
    if (_loading) return;
    final created = await Navigator.of(context).push<OfferService?>(
      MaterialPageRoute<OfferService?>(
        builder: (_) => ServiceFormScreen(api: widget.api, existing: offer, initialCategory: offer == null ? widget.categoryId : null),
      ),
    );
    if (!mounted) return;
    if (created != null) await showServicePublished(context, widget.api, created);
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      appBar: BizAppBar(
        title: Text(s['svcTitle']),
        actions: [IconButton(key: const Key('refresh-category-services'), tooltip: s['refresh'], onPressed: _loading ? null : _load, icon: const Icon(Icons.refresh))],
      ),
      body: _body(s),
    );
  }

  Widget _body(Strings s) {
    if (_failed && _offers == null) {
      return ZErrorState(key: const Key('category-services-error'), title: s['svcLoadFailed'], message: s['loadFailedBody'], retryLabel: s['retry'], onRetry: _load);
    }
    final offers = _offers;
    if (offers == null) return const Center(child: CircularProgressIndicator());
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          ZCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(color: colors.primaryContainer, borderRadius: BorderRadius.circular(ZSpace.radius)),
                      child: Icon(Icons.category_outlined, color: colors.onPrimaryContainer),
                    ),
                    const SizedBox(width: ZSpace.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(widget.title, key: const Key('category-title'), style: theme.textTheme.titleLarge),
                          Text(serviceCountText(s.lang, offers.length), style: theme.textTheme.bodySmall?.copyWith(color: colors.muted)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: ZSpace.md),
                FilledButton.tonalIcon(key: const Key('category-add-service'), onPressed: _loading ? null : () => _edit(), icon: const Icon(Icons.add), label: Text(s['svcAdd'])),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          if (offers.isEmpty)
            ZEmptyState(key: const Key('category-services-empty'), title: s['svcCategoryEmptyTitle'], message: s['svcCategoryEmptyBody'], actionLabel: s['svcAdd'], onAction: () => _edit())
          else
            for (final offer in offers)
              Padding(
                padding: const EdgeInsets.only(bottom: ZSpace.sm),
                child: ZCard(
                  key: Key('category-service-${offer.id}'),
                  onTap: _loading ? null : () => _edit(offer),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: ZSpace.sm,
                        runSpacing: ZSpace.xs,
                        children: [
                          Text(offer.title, style: theme.textTheme.titleMedium),
                          ZStatusBadge(kind: offer.active ? ZStatusKind.success : ZStatusKind.neutral, label: offer.active ? s['svcActive'] : s['svcInactive']),
                        ],
                      ),
                      const SizedBox(height: ZSpace.xs),
                      Text('${s['svcFrom']} ${formatPrice(offer.priceFrom)}', style: theme.textTheme.titleSmall),
                      const SizedBox(height: ZSpace.xs),
                      Row(
                        children: [
                          Icon(Icons.schedule, size: 18, color: colors.primary),
                          const SizedBox(width: ZSpace.sm),
                          Flexible(child: Text('${offer.slotMinutes} ${s['svcMinutes']}', style: TextStyle(color: colors.muted))),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
