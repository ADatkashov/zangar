import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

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
import '../ui/strings_booking.dart' show formatPrice;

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

  @override
  void initState() {
    super.initState();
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

  void _clear() { _search.clear(); _searchChanged(''); }

  /// Ref 31: the full-screen search (Services/Masters/Companies) with the current query carried over.
  void _openSearch() {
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
  }

  @override
  void dispose() {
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

  Widget _buildCatalog(BuildContext context, Widget? child) {
    final u = context.hpx;
    final colors = ZHomeColors.of(context);
    final s = Strings.of(context);
    return ColoredBox(
      color: colors.page,
      child: Column(
        children: [
          Padding(
            padding: EdgeInsets.only(top: u(8), bottom: u(20)),
            child: Column(
              children: [
                Padding(
                  padding: EdgeInsets.only(left: u(6), right: u(9)),
                  child: Row(
                    children: [
                      IconButton(
                        key: const Key('catalog-back'),
                        tooltip: s['back'],
                        onPressed: widget.onBack,
                        icon: Icon(
                          Icons.arrow_back_rounded,
                          color: colors.accent,
                          size: u(39),
                        ),
                      ),
                      SizedBox(width: u(4)),
                      Expanded(
                        child: Text(
                          s['verticalHome'],
                          style: zHomeText(
                            size: u(33),
                            weight: FontWeight.w800,
                            color: colors.ink,
                          ),
                        ),
                      ),
                      IconButton(
                        key: const Key('catalog-favorites-open'),
                        tooltip: s['homeFavorite'],
                        onPressed: () {
                          final api = CheckoutScope.of(context).api;
                          final favoritesApi = api is FavoritesApi ? api as FavoritesApi : const NotConnectedFavoritesApi();
                          Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => FavoritesScreen(api: favoritesApi)));
                        },
                        icon: Icon(
                          Icons.favorite_border_rounded,
                          color: colors.accent,
                          size: u(35),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: u(2)),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: u(23)),
                  child: ValueListenableBuilder(
                    valueListenable: _search,
                    builder: (context, value, _) => TextField(
                      key: const Key('catalog-search'),
                      controller: _search,
                      focusNode: _searchFocus,
                      onChanged: _searchChanged,
                      onSubmitted: (_) => _openSearch(),
                      maxLength: 120,
                      textInputAction: TextInputAction.search, textAlignVertical: TextAlignVertical.center,
                      style: zHomeText(size: u(20), color: colors.ink),
                      decoration: InputDecoration(
                        constraints: const BoxConstraints(minHeight: 48), counterText: '',
                        isDense: true,
                        prefixIconConstraints: const BoxConstraints(),
                        contentPadding: EdgeInsets.symmetric(vertical: u(10.5)),
                        hintText: s['searchHome'],
                        hintStyle: zHomeText(size: u(20), color: colors.ink),
                        prefixIcon: Padding(
                          padding: EdgeInsets.symmetric(horizontal: u(20)),
                          child: Icon(
                            Icons.search_rounded,
                            size: u(33),
                            color: colors.ink,
                          ),
                        ),
                        suffixIcon: value.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: s['catalogClear'],
                                onPressed: _clear,
                                icon: Icon(
                                  Icons.close_rounded,
                                  color: colors.ink,
                                ),
                              ),
                        filled: true,
                        fillColor: colors.field,
                        border: _searchBorder,
                        enabledBorder: _searchBorder,
                        focusedBorder: _searchBorder.copyWith(
                          borderSide: BorderSide(color: colors.accent),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            width: double.infinity,
            child: Padding(
              padding: EdgeInsets.only(bottom: u(28)),
              child: SingleChildScrollView(
                key: const Key('catalog-filters'),
                padding: EdgeInsets.symmetric(horizontal: u(30)),
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _chip(context, null, s['homeAll']),
                    for (final filter in _catalog.filters) ...[
                      SizedBox(width: u(8)),
                      _chip(context, filter.id, filter.title),
                    ],
                  ],
                ),
              ),
            ),
          ),
          if (_catalog.servicesMode && _catalog.total != null)
            Padding(
              padding: EdgeInsets.fromLTRB(u(26), 0, u(26), u(14)),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  _resultsTitle(s),
                  key: const Key('catalog-results-title'),
                  style: zHomeText(size: u(24), color: colors.ink),
                ),
              ),
            ),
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
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(u(23), 0, u(21), u(24)),
                    sliver: _results(context),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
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

  static const _searchBorder = OutlineInputBorder(
    borderRadius: BorderRadius.all(Radius.circular(60)),
    borderSide: BorderSide.none,
  );

  Widget _chip(BuildContext context, String? id, String title) {
    final u = context.hpx;
    final colors = ZHomeColors.of(context);
    final selected = id == _catalog.category;
    final radius = BorderRadius.circular(u(28));
    return Semantics(
      selected: selected,
      button: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.tile,
          borderRadius: radius,
          border: selected ? null : Border.all(color: colors.cardBorder),
          gradient: selected
              ? const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF692BFF), Color(0xFF4100DF)],
                )
              : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: Key('catalog-filter-${id ?? 'all'}'),
            borderRadius: radius,
            onTap: () => _select(id),
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: u(92), minHeight: 28),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: u(24),
                  vertical: u(13),
                ),
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  style: zHomeText(
                    size: u(18.5),
                    weight: FontWeight.w600,
                    color: selected ? Colors.white : colors.ink,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _results(BuildContext context) {
    final u = context.hpx;
    final colors = ZHomeColors.of(context);
    final s = Strings.of(context);
    final services = _catalog.servicesMode;
    final count = services ? _catalog.services.length : _catalog.items.length;
    if (count == 0 && _catalog.loading) {
      return SliverList.builder(
        key: const Key('catalog-loading'),
        itemCount: 5,
        itemBuilder: (context, index) => Container(
          height: u(124),
          margin: EdgeInsets.only(bottom: u(12)),
          decoration: BoxDecoration(
            color: colors.tile,
            borderRadius: BorderRadius.circular(u(21)),
          ),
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
          if (_catalog.loading) {
            return const Center(child: CircularProgressIndicator());
          }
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
            padding: EdgeInsets.only(bottom: u(12)),
            child: _ServiceCard(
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
                  : () => widget.onOpenService!(item.id, _catalog.resolvedCity),
            ),
          );
        }
        final item = _catalog.items[index];
        return Padding(
          padding: EdgeInsets.only(bottom: u(12)),
          child: _CategoryCard(
            key: Key('catalog-category-${item.id}'),
            item: item,
            onTap: () => _select(item.id),
          ),
        );
      },
    );
  }
}

class _ServiceCard extends StatelessWidget {
  Widget _price(BuildContext context, String price) {
    final u = context.hpx;
    return Text(
      price,
      key: Key('catalog-price-${item.id}'),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: zHomeText(
        size: u(22),
        weight: FontWeight.w800,
        color: ZHomeColors.of(context).accent,
      ),
    );
  }

  const _ServiceCard({
    super.key,
    required this.item,
    required this.favorite,
    required this.onFavorite,
    required this.onTap,
  });

  final CatalogService item;
  final bool favorite;
  final VoidCallback? onFavorite;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final u = context.hpx;
    final colors = ZHomeColors.of(context);
    final s = Strings.of(context);
    final radius = BorderRadius.circular(u(21));
    final url = item.imageUrl;
    final placeholder = ColoredBox(
      color: colors.tile,
      child: Center(
        child: Icon(Icons.home_repair_service_rounded, size: u(47), color: colors.icon),
      ),
    );
    final price = switch (item.priceType) {
      'fixed' => formatPrice(item.priceFromTenge),
      'negotiable' => s['detailsPriceNegotiable'],
      'after_diagnostics' => s['detailsPriceDiagnostics'],
      _ => '${s['priceFrom']} ${formatPrice(item.priceFromTenge)}',
    };
    return Material(
      color: colors.card,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: colors.cardBorder),
      ),
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(u(5)),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: u(192),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(u(17)),
                    child: url == null
                        ? placeholder
                        : CachedNetworkImage(
                            imageUrl: url,
                            cacheKey: item.imageCacheKey,
                            fit: BoxFit.cover,
                            placeholder: (_, _) => placeholder,
                            errorWidget: (_, _, _) => placeholder,
                          ),
                  ),
                ),
                SizedBox(width: u(18)),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: u(7)),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: zHomeText(
                            size: u(24),
                            weight: FontWeight.w800,
                            height: 1.12,
                            color: colors.ink,
                          ),
                        ),
                        if (item.description.isNotEmpty) ...[
                          SizedBox(height: u(3)),
                          Text(
                            item.description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: zHomeText(
                              size: u(18),
                              height: 1.17,
                              color: colors.ink,
                            ),
                          ),
                        ],
                        SizedBox(height: u(7)),
                        item.rating == null
                            ? Row(
                                children: [
                                  Icon(
                                    Icons.calendar_today_outlined,
                                    size: u(27),
                                    color: colors.accent,
                                  ),
                                  SizedBox(width: u(10)),
                                  Flexible(child: _price(context, price)),
                                ],
                              )
                            : Row(
                                children: [
                                  Flexible(
                                    child: _Rating(
                                      rating: item.rating,
                                      reviewCount: item.reviewCount,
                                    ),
                                  ),
                                  const Spacer(),
                                  Flexible(child: _price(context, price)),
                                ],
                              ),
                      ],
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.topRight,
                  child: Semantics(checked: favorite, button: true, label: s['homeFavorite'], onTap: onFavorite, excludeSemantics: true, child: IconButton(
                    key: Key('catalog-favorite-${item.id}'),
                    tooltip: s['homeFavorite'],
                    onPressed: onFavorite,
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      favorite
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      color: favorite ? const Color(0xFFE5393B) : colors.accent,
                      size: u(32),
                    ),
                  )),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({super.key, required this.item, required this.onTap});

  final CatalogCategory item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final u = context.hpx;
    final colors = ZHomeColors.of(context);
    final radius = BorderRadius.circular(u(21));
    final url = item.imageUrl;
    final placeholder = ColoredBox(
      color: colors.tile,
      child: Center(
        child: ZCategoryIcon(
          iconKey: item.icon,
          size: u(47),
          color: colors.icon,
        ),
      ),
    );
    return Material(
      color: colors.card,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: colors.cardBorder),
      ),
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(u(5)),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: u(192),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(u(17)),
                    child: url == null
                        ? placeholder
                        : CachedNetworkImage(
                            imageUrl: url,
                            cacheKey: item.imageCacheKey,
                            fit: BoxFit.cover,
                            placeholder: (_, _) => placeholder,
                            errorWidget: (_, _, _) => placeholder,
                          ),
                  ),
                ),
                SizedBox(width: u(22)),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: u(7)),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          style: zHomeText(
                            size: u(24),
                            weight: FontWeight.w800,
                            height: 1.12,
                            color: colors.ink,
                          ),
                        ),
                        if (item.description.isNotEmpty) ...[
                          SizedBox(height: u(3)),
                          Text(
                            item.description,
                            style: zHomeText(
                              size: u(18),
                              height: 1.17,
                              color: colors.ink,
                            ),
                          ),
                        ],
                        SizedBox(height: u(7)),
                        _Rating(rating: item.rating, reviewCount: item.reviewCount),
                      ],
                    ),
                  ),
                ),
                SizedBox(width: u(6)),
                Center(
                  child: Icon(
                    Icons.chevron_right_rounded,
                    size: u(29),
                    color: colors.ink,
                  ),
                ),
                SizedBox(width: u(5)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Rating extends StatelessWidget {
  const _Rating({required this.rating, required this.reviewCount});

  final double? rating;
  final int reviewCount;

  @override
  Widget build(BuildContext context) {
    final u = context.hpx;
    final colors = ZHomeColors.of(context);
    final s = Strings.of(context);
    final value = rating?.toStringAsFixed(1);
    final style = zHomeText(size: u(18), color: colors.ink, height: 1.15);
    if (value == null) {
      return Text(
        s['catalogNoReviews'],
        style: style.copyWith(color: colors.hint),
      );
    }
    return Wrap(
      spacing: u(5),
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Icon(Icons.star_rounded, color: const Color(0xFFFFB900), size: u(25)),
        Text(
          s.lang == 'en' ? value : value.replaceAll('.', ','),
          style: zHomeText(
            size: u(19),
            weight: FontWeight.w800,
            color: colors.ink,
          ),
        ),
        Text(
          '(${MaterialLocalizations.of(context).formatDecimal(reviewCount)})',
          style: style,
        ),
      ],
    );
  }
}
