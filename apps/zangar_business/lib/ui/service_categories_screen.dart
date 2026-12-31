import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'price_format.dart';
import 'service_form_screen.dart';
import 'service_publication.dart';
import 'service_v31.dart';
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
  Widget build(BuildContext context) => ServicePage(title: Strings.of(context)['svcCategoriesTitle'], builder: _body);

  Widget _body(BuildContext context) {
    final s = Strings.of(context);
    if (_failed && _categories == null) {
      return ZErrorState(key: const Key('categories-error'), title: s['svcCategoriesFailed'], message: s['loadFailedBody'], retryLabel: s['retry'], onRetry: _load);
    }
    if (_categories == null) return const Center(child: CircularProgressIndicator());
    final rows = _rows(s);
    final offers = [for (final o in _offers ?? const <OfferService>[]) if (!o.archived) o];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
          child: ServiceSearchField(key: const Key('category-search'), controller: _search, hint: s['svcCategorySearch'], onChanged: (_) => setState(() {})),
        ),
        Expanded(
          child: rows.isEmpty
              ? ZEmptyState(key: const Key('categories-empty'), title: s['svcCategoriesEmptyTitle'], message: s['svcCategoriesEmptyBody'], actionLabel: s['refresh'], onAction: _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                    itemCount: rows.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final row = rows[i];
                      return ZV31ListRow(
                        key: Key('category-${row.id ?? 'none'}'),
                        leading: ServiceThumb(title: row.title),
                        title: row.title,
                        subtitle: serviceCountText(s.lang, offers.where((offer) => offer.categoryId == row.id).length),
                        onTap: () => _open(row.id, row.title),
                      );
                    },
                  ),
                ),
        ),
      ],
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

  @override
  Widget build(BuildContext context) => ServicePage(title: widget.title, titleKey: const Key('category-title'), builder: _body);

  Widget _row(BuildContext context, OfferService offer) {
    final s = Strings.of(context);
    final status = offer.awaitsModeration
        ? s['svcStatusModeration']
        : offer.rejected
        ? s['svcStatusRejected']
        : offer.active
        ? s['svcActiveShort']
        : s['svcInactiveShort'];
    return ZV31ListRow(
      key: Key('category-service-${offer.id}'),
      leading: ServiceThumb(title: offer.title, url: offer.imageUrl),
      title: offer.title,
      subtitle: status,
      trailing: '${s['svcFrom']} ${formatPrice(offer.priceFrom)}',
      onTap: _loading ? null : () => _edit(offer),
    );
  }

  Widget _body(BuildContext context) {
    final s = Strings.of(context);
    if (_failed && _offers == null) {
      return ZErrorState(key: const Key('category-services-error'), title: s['svcLoadFailed'], message: s['loadFailedBody'], retryLabel: s['retry'], onRetry: _load);
    }
    final offers = _offers;
    if (offers == null) return const Center(child: CircularProgressIndicator());
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        children: [
          if (offers.isEmpty)
            ZEmptyState(key: const Key('category-services-empty'), title: s['svcCategoryEmptyTitle'], message: s['svcCategoryEmptyBody'])
          else
            for (final (i, offer) in offers.indexed) ...[
              if (i > 0) const Divider(height: 1),
              _row(context, offer),
            ],
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const Key('category-add-service'),
            onPressed: _loading ? null : () => _edit(),
            icon: const Icon(Icons.add, size: 20),
            label: Text(s['svcAdd']),
          ),
        ],
      ),
    );
  }
}
