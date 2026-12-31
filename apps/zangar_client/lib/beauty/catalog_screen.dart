import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../auth/auth_guard.dart';
import '../marketing/growth_api.dart';
import '../marketing/search_reporter.dart';
import '../shell/city_picker_screen.dart';
import '../shell/scope.dart';
import '../ui/strings.dart';
import 'beauty_store.dart';
import 'beauty_text.dart';
import 'beauty_ui.dart';
import 'catalog_controller.dart';
import 'category_tiles.dart';
import 'filters_sheet.dart';
import 'salon_list_card.dart';
import 'salon_screen.dart';

/// «Красота»: city, search, categories, quick filters and the salons of the city.
class BeautyCatalogScreen extends StatefulWidget {
  const BeautyCatalogScreen({super.key, required this.store});
  final BeautyStore store;

  @override
  State<BeautyCatalogScreen> createState() => _BeautyCatalogScreenState();
}

class _BeautyCatalogScreenState extends State<BeautyCatalogScreen> {
  late final CatalogController _c = CatalogController(widget.store.api, widget.store.location);
  final _scroll = ScrollController();
  final _search = TextEditingController();
  final _searches = SearchReporter(service: beautyDirection);
  final _viewedCategories = <String>{};
  GrowthApi? _growth;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.hasClients && _scroll.position.extentAfter < 600) unawaited(_c.loadMore());
    });
    _c.addListener(() {
      if (!_c.loading && _c.error == null) _searches.observe(_c.query, _c.total, category: _c.categoryId);
    });
  }

  void _selectCategory(String? id) {
    _c.setCategory(id);
    if (id == null) return;
    final key = 'cv:$id:${marketingDay()}';
    if (_growth != null && _viewedCategories.add(key)) {
      reportMarketingEvent(_growth, 'category_viewed', dedupeKey: key, props: {'category': id}, service: beautyDirection);
    }
  }

  void _openSalon(String id) {
    _searches.flush(_growth);
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SalonScreen(store: widget.store, salonId: id)));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _growth = signedInGrowthOf(context);
    final home = ShellScope.of(context).home;
    unawaited(_c.open(Strings.of(context).lang, home.citySlug));
    if (AuthGuard.isSignedIn(context) && widget.store.favoriteSalons == null) unawaited(widget.store.loadFavorites());
  }

  @override
  void dispose() {
    _searches.flush(_growth);
    _c.dispose();
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _city() async {
    await openCityPicker(context);
    if (!mounted) return;
    await _c.open(Strings.of(context).lang, ShellScope.of(context).home.citySlug);
  }

  Future<void> _filters() async {
    final picked = await showBeautyFilters(context, sort: _c.sort, today: _c.availableToday);
    if (picked != null) _c.setFilters(sort: picked.sort, availableToday: picked.today);
  }

  Future<void> _near() async {
    final s = Strings.of(context);
    final ok = await _c.sortByDistance();
    if (!ok && mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['beLocationOff'])));
  }

  void _favorite(SalonCard salon) {
    final s = Strings.of(context);
    AuthGuard.require(context, reasonKey: 'authGuardFavorite', action: () async {
      final ok = await widget.store.setFavorite(salon, !widget.store.isFavorite(salon.id));
      if (!ok && mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['beActionFailed'])));
    });
  }

  @override
  Widget build(BuildContext context) {
    return BeautyPage(
      builder: (context) => ListenableBuilder(
        listenable: Listenable.merge([_c, widget.store, ShellScope.of(context).home]),
        builder: (context, _) => Column(children: [
          _header(context),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _c.search,
              child: ListView(
                key: const Key('beauty-catalog'),
                controller: _scroll,
                physics: const AlwaysScrollableScrollPhysics(),
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                children: _body(context),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _header(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final city = ShellScope.of(context).home.cityName;
    return ZPageHeader(
      title: s['beTitle'],
      backLabel: s['detailsBack'],
      onBack: () => Navigator.of(context).maybePop(),
      trailing: ActionChip(
        key: const Key('beauty-city'),
        backgroundColor: c.tile,
        shape: const StadiumBorder(),
        side: BorderSide.none,
        onPressed: _city,
        label: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(city ?? s['hubChooseCity'], style: zHomeText(size: u(28), weight: FontWeight.w700, color: c.ink)),
          Icon(Icons.expand_more_rounded, size: u(36), color: c.accent),
        ]),
      ),
    );
  }

  Widget _searchRow(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final pill = OutlineInputBorder(borderRadius: BorderRadius.circular(u(44)), borderSide: BorderSide.none);
    return Padding(
      padding: EdgeInsets.fromLTRB(u(37), u(8), u(37), u(24)),
      child: Row(children: [
        Expanded(
          child: TextField(
            key: const Key('beauty-search'),
            controller: _search,
            onChanged: _c.setQuery,
            textInputAction: TextInputAction.search,
            style: zHomeText(size: u(30), color: c.ink),
            decoration: InputDecoration(
              hintText: s['beSearch'],
              hintStyle: zHomeText(size: u(28), color: c.hint),
              prefixIcon: Icon(Icons.search_rounded, color: c.hint),
              filled: true,
              fillColor: c.field,
              isDense: true,
              border: pill,
              enabledBorder: pill,
              focusedBorder: pill.copyWith(borderSide: BorderSide(color: c.accent)),
            ),
          ),
        ),
        SizedBox(width: u(16)),
        IconButton.filled(
          key: const Key('beauty-filters'),
          tooltip: s['beFilters'],
          style: IconButton.styleFrom(backgroundColor: c.tile, foregroundColor: c.accent, minimumSize: const Size(48, 48)),
          onPressed: _filters,
          icon: const Icon(Icons.tune_rounded),
        ),
      ]),
    );
  }

  List<Widget> _body(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    return [
      _searchRow(context),
      CategoryTiles(categories: _c.categories, selected: _c.categoryId, onSelected: _selectCategory),
      SizedBox(height: u(24)),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: u(37)),
        child: Row(children: [
          BeautyChip(key: const Key('chip-today'), label: s['beToday'], selected: _c.availableToday, onTap: () => _c.setFilters(availableToday: !_c.availableToday)),
          SizedBox(width: u(14)),
          BeautyChip(key: const Key('chip-near'), label: s['beNear'], selected: _c.sort == 'distance', onTap: _near),
          SizedBox(width: u(14)),
          BeautyChip(key: const Key('chip-top'), label: s['beTop'], selected: _c.sort == 'rating', onTap: () => _c.setFilters(sort: 'rating')),
        ]),
      ),
      Padding(
        padding: EdgeInsets.fromLTRB(u(37), u(28), u(37), u(14)),
        child: Row(children: [
          Expanded(child: Text(s['beSalonsNear'], style: zHomeText(size: u(34), weight: FontWeight.w800, color: ZHomeColors.of(context).ink))),
          if (!_c.loading && _c.error == null) Text(s['beFound'].replaceAll('{n}', '${_c.total}'), style: zHomeText(size: u(26), color: ZHomeColors.of(context).hint)),
        ]),
      ),
      ..._results(context),
      SizedBox(height: u(48)),
    ];
  }

  List<Widget> _results(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    if (_c.loading) return [Padding(padding: EdgeInsets.all(u(80)), child: const Center(key: Key('beauty-loading'), child: CircularProgressIndicator()))];
    final error = _c.error;
    if (error != null) {
      return [BeautyMessage(key: const Key('beauty-error'), icon: Icons.cloud_off_rounded, title: error.offline ? errorText(s, error) : s['beLoadFailed'], action: s['retry'], onAction: _c.search)];
    }
    if (_c.salons.isEmpty) return [BeautyMessage(key: const Key('beauty-empty'), icon: Icons.search_off_rounded, title: s['beEmpty'], body: s['beEmptySub'])];
    return [
      for (final salon in _c.salons)
        Padding(
          padding: EdgeInsets.fromLTRB(u(37), 0, u(37), u(20)),
          child: SalonListCard(
            salon: salon,
            favorite: widget.store.isFavorite(salon.id),
            onFavorite: () => _favorite(salon),
            onTap: () => _openSalon(salon.id),
          ),
        ),
      if (_c.loadingMore) const Center(child: CircularProgressIndicator()),
    ];
  }
}
