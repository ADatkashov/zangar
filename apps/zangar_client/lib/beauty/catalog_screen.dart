import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../marketing/growth_api.dart';
import '../marketing/search_reporter.dart';
import '../shell/scope.dart';
import '../ui/strings.dart';
import 'beauty_store.dart';
import 'beauty_text.dart';
import 'beauty_ui.dart';
import 'catalog_controller.dart';
import 'filters_screen.dart';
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
  }

  @override
  void dispose() {
    _searches.flush(_growth);
    _c.dispose();
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _filters() async {
    final picked = await openBeautyFilters(context, sort: _c.sort, categoryId: _c.categoryId, categories: _c.categories);
    if (picked == null || !mounted) return;
    if (picked.categoryId != _c.categoryId) _selectCategory(picked.categoryId);
    if (picked.sort == _c.sort) return;
    if (picked.sort == 'distance') return _near();
    _c.setFilters(sort: picked.sort);
  }

  Future<void> _near() async {
    final s = Strings.of(context);
    final ok = await _c.sortByDistance();
    if (!ok && mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['beLocationOff'])));
  }

  @override
  Widget build(BuildContext context) {
    return BeautyPage(
      builder: (context) => ListenableBuilder(
        listenable: _c,
        builder: (context, _) => Column(children: [
          // 127:104758: the city is chosen on Home, the bar holds only the title.
          beautyAppBar(context, Strings.of(context)['beTitle'], Strings.of(context)['detailsBack']),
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

  List<Widget> _chips(BuildContext context) {
    final s = Strings.of(context);
    final chosen = _c.categories.where((c) => c.id == _c.categoryId).firstOrNull;
    return [
      BeautyChip(
        key: const Key('chip-all'),
        label: s['beAll'],
        selected: _c.categoryId == null && !_c.availableToday,
        onTap: () {
          _c.categoryId = null;
          _c.setFilters(availableToday: false);
        },
      ),
      if (chosen != null) BeautyChip(key: const Key('chip-category'), label: chosen.title, selected: true, onTap: () => _selectCategory(null)),
      BeautyChip(key: const Key('chip-today'), label: s['beToday'], selected: _c.availableToday, onTap: () => _c.setFilters(availableToday: !_c.availableToday)),
      BeautyChip(key: const Key('chip-near'), label: s['beNear'], selected: _c.sort == 'distance', onTap: _near),
    ];
  }

  List<Widget> _body(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
        child: ZV31Search(
          key: const Key('beauty-search'),
          controller: _search,
          hint: s['beSearch'],
          clearLabel: s['srClear'],
          onChanged: _c.setQuery,
          onFilter: _filters,
          filterLabel: s['beFilters'],
        ),
      ),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        // The frame's chips sit in 48 dp holders with 10 dp of their own on each side.
        padding: const EdgeInsets.symmetric(horizontal: 30),
        child: Row(spacing: 26, children: _chips(context)),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
        child: !_c.loading && _c.error == null ? Text(s['beFound'].replaceAll('{n}', '${_c.total}'), style: muted) : const SizedBox.shrink(),
      ),
      ..._results(context),
      const SizedBox(height: 24),
    ];
  }

  List<Widget> _results(BuildContext context) {
    final s = Strings.of(context);
    if (_c.loading) {
      return [Padding(key: const Key('beauty-loading'), padding: const EdgeInsets.symmetric(horizontal: 20), child: ZV31Skeleton(label: s['beTitle'], hero: false))];
    }
    final error = _c.error;
    if (error != null) {
      return [BeautyMessage(key: const Key('beauty-error'), icon: Icons.cloud_off_rounded, title: error.offline ? errorText(s, error) : s['beLoadFailed'], action: s['retry'], onAction: _c.search)];
    }
    if (_c.salons.isEmpty) return [BeautyMessage(key: const Key('beauty-empty'), icon: Icons.search_off_rounded, title: s['beEmpty'], body: s['beEmptySub'])];
    return [
      for (final salon in _c.salons)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: SalonListCard(salon: salon, onTap: () => _openSalon(salon.id)),
        ),
      if (_c.loadingMore) const Center(child: CircularProgressIndicator()),
    ];
  }
}
