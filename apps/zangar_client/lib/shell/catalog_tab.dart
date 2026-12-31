import 'package:material_ui/material_ui.dart';
import '../marketing/growth_api.dart';
import '../marketing/search_reporter.dart';
import 'package:zangar_design/zangar_design.dart';

import '../verticals/direction_closed.dart';
import '../account/account_widgets.dart' show AccountTheme;
import '../auth/auth_guard.dart';
import '../catalog/catalog_controller.dart';
import '../catalog/catalog_repository.dart';
import '../checkout/scope.dart' show CheckoutScope;
import '../favorites/favorites_api.dart';
import '../favorites/favorites_screen.dart';
import '../home/home_controller.dart';
import '../search/search_api.dart';
import '../search/search_screen.dart';
import '../ui/strings.dart';
import 'catalog_cards.dart';
import 'catalog_filters.dart';
import 'catalog_popular.dart';

/// Where Home sends the user: a category tile selects that category, the search bar focuses the search field.
/// Identity matters: a new request is applied once, even when it carries the same values as the previous one.
class CatalogRequest {
  const CatalogRequest({this.category, this.query = '', this.focusSearch = false});
  final String? category;
  final String query;
  final bool focusSearch;
}

class CatalogTab extends StatefulWidget {
  const CatalogTab({
    super.key,
    required this.repository,
    required this.city,
    required this.onBack,
    this.onOpenService,
    this.home,
    this.request,
  });

  final CatalogRepository? repository;
  final String? city;
  final VoidCallback onBack;

  /// Opens the details of a concrete service (null: the cards are not tappable, e.g. in isolated tests).
  final void Function(String id, String? city)? onOpenService;

  /// Source of the favourite state shared with Home and the details screen.
  final HomeController? home;
  final CatalogRequest? request;

  @override
  State<CatalogTab> createState() => _CatalogTabState();
}

class _CatalogTabState extends State<CatalogTab> {
  late final _catalog = CatalogController(widget.repository);
  final _search = TextEditingController();
  final _scroll = ScrollController();
  final _searchFocus = FocusNode();
  final _viewedCategories = <String>{};
  final _searches = SearchReporter();
  // Kept for [dispose], where the context can no longer be read.
  GrowthApi? _growth;

  void _viewCategory(String? id) => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || id == null) return;
        final growth = signedInGrowthOf(context);
        final key = 'cv:$id:${marketingDay()}';
        if (growth != null && _viewedCategories.add(key)) reportMarketingEvent(growth, 'category_viewed', dedupeKey: key, props: {'category': id});
      });

  void _observeSearch() {
    final total = _catalog.total;
    if (_catalog.loading || _catalog.error != null || total == null) return;
    _growth = signedInGrowthOf(context);
    _searches.observe(_catalog.query, total, category: _catalog.category);
  }

  void _reportSearch() => _searches.flush(signedInGrowthOf(context));

  @override
  void initState() {
    super.initState();
    _catalog.addListener(_observeSearch);
    final request = widget.request;
    if (request != null) _apply(request);
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 220) _catalog.loadMore();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _configure();
  }

  @override
  void didUpdateWidget(CatalogTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.city != widget.city) _configure();
    final request = widget.request;
    if (request != null && !identical(request, oldWidget.request)) {
      _apply(request);
    }
  }

  void _apply(CatalogRequest request) {
    _search.text = request.query;
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _catalog.apply(category: request.category, query: request.query);
    _viewCategory(request.category);
    if (request.focusSearch) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _searchFocus.requestFocus();
      });
    }
  }

  void _configure() {
    final locale = Strings.of(context).lang;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _catalog.configure(language: locale, city: widget.city);
    });
  }

  void _clear() { _reportSearch(); _search.clear(); _searchChanged(''); }

  /// Ref 31: the full-screen search (Services/Masters/Companies) with the current query carried over.
  void _openSearch() {
    _searches.discard(); // the full-screen search reports it
    final api = CheckoutScope.of(context).api;
    final searchApi = api is SearchApi ? api as SearchApi : const NotConnectedSearchApi();
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SearchScreen(api: searchApi, initialQuery: _search.text, city: widget.city)));
  }

  void _searchChanged(String text) {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _catalog.search(text);
  }

  void _select(String? id) {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _searchFocus.unfocus(); // a focused field would pop the keyboard back up when a details screen above is closed
    _catalog.select(id);
    _viewCategory(id);
  }

  @override
  void dispose() {
    _searches.flush(_growth);
    _search.dispose();
    _searchFocus.dispose();
    _scroll.dispose();
    _catalog.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        return ZHomeScale(
          unit: (box.maxWidth / 640).clamp(.50, .80).toDouble(),
          child: ListenableBuilder(
            listenable: _catalog,
            builder: _buildCatalog,
          ),
        );
      },
    );
  }

  Widget _buildCatalog(BuildContext context, Widget? child) => AccountTheme(builder: _catalogBody);

  Widget _catalogBody(BuildContext context) {
    final z = ZV31.of(context);
    final s = Strings.of(context);
    OutlineInputBorder border([Color? color]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(z.radiusControl),
          borderSide: color == null ? BorderSide.none : BorderSide(color: color, width: 2),
        );
    final large = MediaQuery.textScalerOf(context).scale(10) > 13;
    return ColoredBox(
      color: z.bg,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
            child: Row(children: [
              ZV31IconButton(
                key: const Key('catalog-back'),
                glyph: ZV31Glyph.arrowLeft,
                label: s['back'],
                onPressed: () {
                  _reportSearch();
                  widget.onBack();
                },
              ),
              Expanded(child: Semantics(header: true, child: Text(s['verticalHome'], textAlign: TextAlign.center, style: ZV31Text.subtitle.copyWith(color: z.ink)))),
              IconButton(
                key: const Key('catalog-favorites-open'),
                tooltip: s['homeFavorite'],
                constraints: const BoxConstraints.tightFor(width: 48, height: 48),
                onPressed: () {
                  final api = CheckoutScope.of(context).api;
                  final favoritesApi = api is FavoritesApi ? api as FavoritesApi : const NotConnectedFavoritesApi();
                  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => FavoritesScreen(api: favoritesApi)));
                },
                icon: Icon(Icons.favorite_border_rounded, color: z.ink, size: 24),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: ValueListenableBuilder(
              valueListenable: _search,
              builder: (context, value, _) => TextField(
                key: const Key('catalog-search'),
                controller: _search,
                focusNode: _searchFocus,
                onChanged: _searchChanged,
                onSubmitted: (_) => _openSearch(),
                maxLength: 120,
                textInputAction: TextInputAction.search,
                style: ZV31Text.bodyStrong.copyWith(color: z.ink),
                decoration: InputDecoration(
                  counterText: '',
                  hintText: s['searchHome'],
                  hintStyle: ZV31Text.body.copyWith(color: z.inkMuted),
                  filled: true,
                  fillColor: z.surfaceAlt,
                  contentPadding: const EdgeInsets.symmetric(vertical: 16),
                  border: border(),
                  enabledBorder: border(),
                  focusedBorder: border(z.primary),
                  prefixIconConstraints: const BoxConstraints(minWidth: 50, minHeight: 56),
                  prefixIcon: Center(widthFactor: 1, child: ZV31Icon(ZV31Glyph.search, size: 22, color: z.ink)),
                  suffixIcon: value.text.isEmpty ? null : ZV31IconButton(glyph: ZV31Glyph.close, label: s['catalogClear'], onPressed: _clear),
                ),
              ),
            ),
          ),
          // With large text they scroll with the results, which would otherwise have no room left.
          if (!large) ..._narrowing(context),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _catalog.refresh,
              child: CustomScrollView(
                key: const Key('catalog'),
                controller: _scroll,
                physics: const AlwaysScrollableScrollPhysics(),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: [
                  if (large) SliverList(delegate: SliverChildListDelegate(_narrowing(context))),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                    sliver: _results(context),
                  ),
                  if (!_catalog.servicesMode && _catalog.error == null) ?catalogPopular(context, widget.home),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The category filters and, for a category or a search, how many services it holds.
  List<Widget> _narrowing(BuildContext context) {
    final z = ZV31.of(context);
    final s = Strings.of(context);
    return [
      CatalogFilters(
        filters: _catalog.filters,
        selected: _catalog.category,
        narrowed: _catalog.category != null || _search.text.isNotEmpty,
        icons: {for (final c in _catalog.items) c.id: c.icon},
        onSelect: _select,
      ),
      if (_catalog.servicesMode && _catalog.total != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              _resultsTitle(s),
              key: const Key('catalog-results-title'),
              style: ZV31Text.caption.copyWith(color: z.inkMuted),
            ),
          ),
        ),
    ];
  }

  String _resultsTitle(Strings s) {
    final id = _catalog.category;
    final name = id == null
        ? null
        : _catalog.filters.where((f) => f.id == id).firstOrNull?.title;
    final label = name == null
        ? s['catalogFound']
        : s['catalogInCategory'].replaceFirst('{category}', name);
    return '$label (${_catalog.total})';
  }

  Widget _results(BuildContext context) {
    final z = ZV31.of(context);
    final s = Strings.of(context);
    final services = _catalog.servicesMode;
    final count = services ? _catalog.services.length : _catalog.items.length;
    if (isDirectionClosed(_catalog.error)) return const SliverToBoxAdapter(child: DirectionClosedCard());
    if (count == 0 && _catalog.loading) {
      return SliverList.builder(
        key: const Key('catalog-loading'),
        itemCount: 5,
        itemBuilder: (context, index) => Container(
          height: 112,
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusCard)),
        ),
      );
    }
    if (count == 0 && _catalog.error == null) {
      return SliverToBoxAdapter(
        child: Center(
          child: Text(s['catalogEmpty'], key: const Key('catalog-empty')),
        ),
      );
    }
    final hasFooter =
        _catalog.error != null || _catalog.loading || _catalog.hasMore;
    return SliverList.builder(
      itemCount: count + (hasFooter ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == count) {
          if (_catalog.error != null) {
            return Column(
              key: const Key('catalog-error'),
              children: [
                Text(s['catalogError'], textAlign: TextAlign.center),
                TextButton(onPressed: _catalog.retry, child: Text(s['retry'])),
              ],
            );
          }
          if (_catalog.loading) return const Center(child: CircularProgressIndicator());
          return Center(
            child: TextButton(
              onPressed: _catalog.loadMore,
              child: Text(s['catalogMore']),
            ),
          );
        }
        if (services) {
          final item = _catalog.services[index];
          final override = widget.home?.favoriteOverride(item.id);
          final shown = override ?? item.favorite;
          if (override != null && override != item.favorite) {
            // The tap was made elsewhere (details, Home): fold it into the loaded list so it outlives Home's reload.
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _catalog.markFavorite(item.id, override);
            });
          }
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: CatalogServiceCard(
              key: Key('service-${item.id}'),
              item: item,
              favorite: shown,
              onFavorite: widget.home == null
                  ? null
                  : () => AuthGuard.require(
                        context,
                        reasonKey: 'authGuardFavorite',
                        action: () {
                          widget.home!.toggleFavorite(item.id, current: shown);
                          _catalog.markFavorite(item.id, !shown);
                        },
                      ),
              onTap: widget.onOpenService == null
                  ? null
                  : () {
                      _reportSearch();
                      widget.onOpenService!(item.id, _catalog.resolvedCity);
                    },
            ),
          );
        }
        final item = _catalog.items[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: CatalogCategoryCard(
            key: Key('catalog-category-${item.id}'),
            item: item,
            onTap: () => _select(item.id),
          ),
        );
      },
    );
  }
}
