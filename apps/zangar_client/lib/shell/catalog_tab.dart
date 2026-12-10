import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../catalog/catalog_controller.dart';
import '../catalog/catalog_repository.dart';
import '../ui/strings.dart';

class CatalogTab extends StatefulWidget {
  const CatalogTab({
    super.key,
    required this.repository,
    required this.city,
    required this.onBack,
    required this.onCategory,
  });

  final CatalogRepository? repository;
  final String? city;
  final VoidCallback onBack;
  final void Function(String category, String? city) onCategory;

  @override
  State<CatalogTab> createState() => _CatalogTabState();
}

class _CatalogTabState extends State<CatalogTab> {
  late final _catalog = CatalogController(widget.repository);
  final _search = TextEditingController();
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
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
  }

  void _configure() {
    final locale = Strings.of(context).lang;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _catalog.configure(language: locale, city: widget.city);
    });
  }

  void _clear() {
    _search.clear();
    _searchChanged('');
  }

  void _searchChanged(String text) {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _catalog.search(text);
  }

  void _select(String? id) {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _catalog.select(id);
  }

  @override
  void dispose() {
    _search.dispose();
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
                          s['tabCatalog'],
                          style: zHomeText(
                            size: u(32),
                            weight: FontWeight.w800,
                            color: colors.ink,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: s['homeFavorite'],
                        onPressed: () => ScaffoldMessenger.of(context)
                            .showSnackBar(
                              SnackBar(
                                content: Text(s['catalogFavoritesPending']),
                              ),
                            ),
                        icon: Icon(
                          Icons.favorite_border_rounded,
                          color: colors.accent,
                          size: u(35),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: u(8)),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: u(23)),
                  child: ValueListenableBuilder(
                    valueListenable: _search,
                    builder: (context, value, _) => TextField(
                      key: const Key('catalog-search'),
                      controller: _search,
                      onChanged: _searchChanged,
                      maxLength: 120,
                      textInputAction: TextInputAction.search,
                      style: zHomeText(size: u(22), color: colors.ink),
                      decoration: InputDecoration(
                        counterText: '',
                        isDense: true,
                        prefixIconConstraints: const BoxConstraints(),
                        contentPadding: EdgeInsets.symmetric(vertical: u(12)),
                        hintText: s['searchHome'],
                        hintStyle: zHomeText(size: u(22), color: colors.ink),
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
                      SizedBox(width: u(6)),
                      _chip(context, filter.id, filter.title),
                    ],
                  ],
                ),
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
                  horizontal: u(21),
                  vertical: u(10),
                ),
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  style: zHomeText(
                    size: u(18),
                    weight: FontWeight.w700,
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
    if (_catalog.items.isEmpty && _catalog.loading) {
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
    if (_catalog.items.isEmpty && _catalog.error == null) {
      return SliverToBoxAdapter(
        child: Center(
          child: Text(s['catalogEmpty'], key: const Key('catalog-empty')),
        ),
      );
    }
    final hasFooter =
        _catalog.error != null || _catalog.loading || _catalog.hasMore;
    return SliverList.builder(
      itemCount: _catalog.items.length + (hasFooter ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == _catalog.items.length) {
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
        final item = _catalog.items[index];
        return Padding(
          padding: EdgeInsets.only(bottom: u(12)),
          child: _CategoryCard(
            key: Key('catalog-category-${item.id}'),
            item: item,
            onTap: () => widget.onCategory(item.id, _catalog.resolvedCity),
          ),
        );
      },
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
                        _CategoryRating(item: item),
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

class _CategoryRating extends StatelessWidget {
  const _CategoryRating({required this.item});

  final CatalogCategory item;

  @override
  Widget build(BuildContext context) {
    final u = context.hpx;
    final colors = ZHomeColors.of(context);
    final s = Strings.of(context);
    final value = item.rating?.toStringAsFixed(1);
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
          '(${MaterialLocalizations.of(context).formatDecimal(item.reviewCount)})',
          style: style,
        ),
      ],
    );
  }
}
