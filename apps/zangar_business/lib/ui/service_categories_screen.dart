import 'biz_chrome.dart';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'biz_colors.dart';
import 'price_format.dart';
import 'service_category_step.dart' show serviceCategoryIcon;
import 'service_field.dart';
import 'service_form_screen.dart';
import 'service_publication.dart';
import 'strings.dart';
import '../realtime/live_reload.dart';

/// Catalog categories of the company's offers. Counts are computed from the partner's own list:
/// the contract returns categories without an icon or a service count.
class ServiceCategoriesScreen extends StatefulWidget {
  const ServiceCategoriesScreen({super.key, required this.api});

  final ServicesApi api;

  @override
  State<ServiceCategoriesScreen> createState() => _ServiceCategoriesScreenState();
}

class _ServiceCategoriesScreenState extends State<ServiceCategoriesScreen> with LiveReload<ServiceCategoriesScreen> {
  List<ServiceCategory>? _categories;
  List<OfferService>? _offers;
  bool _failed = false;
  bool _loading = false;
  final _search = TextEditingController();

  @override
  Set<String> get liveTopics => const {RealtimeTopics.membership, RealtimeTopics.application};

  @override
  Future<void> liveReload() async {
    final (categories, offers) = await (widget.api.categories(), widget.api.list()).wait;
    if (mounted) setState(() { _categories = categories; _offers = offers; _failed = false; });
  }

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
    final offers = [for (final o in _offers ?? const <OfferService>[]) if (!o.archived) o];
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
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: s['svcCategorySearch'],
              filled: true,
              fillColor: ZangarColors.of(context).primaryContainer.withValues(alpha: .6),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
            ),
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
    final offers = [for (final o in _offers ?? const <OfferService>[]) if (!o.archived) o];
    final count = offers.where((offer) => offer.categoryId == row.id).length;
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    return SoftCard(
      key: Key('category-${row.id ?? 'none'}'),
      onTap: () => _open(row.id, row.title),
      child: Row(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(color: colors.primaryContainer, borderRadius: BorderRadius.circular(18)),
            child: Icon(serviceCategoryIcon(row.title), color: colors.primary, size: 32),
          ),
          const SizedBox(width: ZSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(row.title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: ZSpace.xs),
                Text(serviceCountText(s.lang, count), style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted)),
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: colors.primary),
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

class _CategoryServicesScreenState extends State<CategoryServicesScreen> with LiveReload<CategoryServicesScreen> {
  List<OfferService>? _offers;
  bool _failed = false;
  bool _loading = false;

  @override
  Set<String> get liveTopics => const {RealtimeTopics.membership, RealtimeTopics.application};

  @override
  Future<void> liveReload() async {
    final all = await widget.api.list();
    if (mounted) setState(() { _offers = [for (final offer in all) if (offer.categoryId == widget.categoryId && !offer.archived) offer]; _failed = false; });
  }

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
      setState(() => _offers = [for (final offer in all) if (offer.categoryId == widget.categoryId && !offer.archived) offer]);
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

  Widget _cover(OfferService offer) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final url = offer.imageUrl;
    Widget fallback() => Container(
          width: 92,
          height: 92,
          decoration: BoxDecoration(
            color: dark ? BizColors.brandSurfaceDark : BizColors.brandSurface,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(Icons.handyman_outlined, color: BizColors.brand, size: 34),
        );
    if (url == null || url.isEmpty) return fallback();
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Image.network(
        url,
        width: 92,
        height: 92,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stack) => fallback(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      appBar: BizAppBar(
        title: Text(s['svcInCategory']),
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
          // Ref 46 header: category tile + count, add-service pill at right.
          SoftCard(
            child: Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: Theme.of(context).brightness == Brightness.dark ? BizColors.brandSurfaceDark : BizColors.brandSurface,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(serviceCategoryIcon(widget.title), color: BizColors.brand, size: 28),
                ),
                const SizedBox(width: ZSpace.md),
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.title, key: const Key('category-title'), style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                      Text(serviceCountText(s.lang, offers.length), style: theme.textTheme.bodySmall?.copyWith(color: colors.muted)),
                    ],
                  ),
                ),
                Flexible(
                  flex: 3,
                  fit: FlexFit.loose,
                  child: OutlinedButton.icon(
                  key: const Key('category-add-service'),
                  onPressed: _loading ? null : () => _edit(),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: BizColors.brand,
                    side: const BorderSide(color: BizColors.brand),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                    padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.sm),
                  ),
                  icon: const Icon(Icons.add, size: 18),
                  label: Text(s['svcAdd']),
                  ),
                ),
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
                child: SoftCard(
                  padding: const EdgeInsets.all(ZSpace.sm + 2),
                  key: Key('category-service-${offer.id}'),
                  onTap: _loading ? null : () => _edit(offer),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _cover(offer),
                      const SizedBox(width: ZSpace.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    offer.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                                  ),
                                ),
                                IconButton(
                                  key: Key('category-service-more-${offer.id}'),
                                  tooltip: s['svcEditService'],
                                  onPressed: _loading ? null : () => _edit(offer),
                                  icon: const Icon(Icons.more_horiz, color: BizColors.brand),
                                  visualDensity: VisualDensity.compact,
                                ),
                              ],
                            ),
                            Text(formatPrice(offer.priceFrom), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                            const SizedBox(height: ZSpace.xs),
                            Row(
                              children: [
                                const Icon(Icons.schedule_outlined, size: 18, color: BizColors.brand),
                                const SizedBox(width: ZSpace.xs),
                                Flexible(child: Text(formatServiceDuration(s, offer.slotMinutes), style: TextStyle(color: colors.muted))),
                              ],
                            ),
                            const SizedBox(height: ZSpace.xs),
                            ServiceStatePill(
                              live: offer.active && !offer.awaitsModeration && !offer.rejected,
                              label: offer.awaitsModeration
                                  ? s['svcStatusModeration']
                                  : offer.rejected
                                  ? s['svcStatusRejected']
                                  : offer.active
                                  ? s['svcActiveShort']
                                  : s['svcInactiveShort'],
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
    );
  }
}
