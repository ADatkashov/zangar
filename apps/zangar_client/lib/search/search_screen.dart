import 'dart:async';
import 'package:flutter/services.dart' show FilteringTextInputFormatter;

import 'package:material_ui/material_ui.dart';
import '../marketing/growth_api.dart';
import '../marketing/search_reporter.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_widgets.dart' show AccountTheme;
import '../home/master_screen.dart' show openMaster;
import '../shell/city_picker_screen.dart' show openCityPicker;
import '../shell/scope.dart' show ShellScope;
import '../ui/strings.dart';
import 'search_api.dart';
import 'search_cards.dart';
import 'search_controller.dart';
import 'search_service_card.dart';

/// Ref 31: full-screen search with Services / Masters / Companies tabs. Services carry the server-side
/// sorts; the city chip reuses the existing city picker. A master card opens the master's profile; company
/// cards are informational — there is no company profile in the contract, so no fake navigation is invented.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, required this.api, this.initialQuery = '', this.city, this.openFilters = false, this.initialTab = SearchTab.services});
  final SearchApi api;
  final String initialQuery;

  /// Opened from the filter button of Home: the filter sheet is shown at once.
  final bool openFilters;

  /// The result tab shown first ("Masters and companies" of the Services tab opens the masters).
  final SearchTab initialTab;

  /// null = the server resolves the user's profile city.
  final String? city;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  CatalogSearchController? _ctl;
  final _text = TextEditingController();
  Timer? _debounce;
  bool _started = false;
  final _searches = SearchReporter();
  // Kept for [dispose], where the context can no longer be read.
  GrowthApi? _growth;

  void _reportSearch() => _searches.flush(signedInGrowthOf(context));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _text.text = widget.initialQuery;
      _ctl = CatalogSearchController(widget.api)
        ..lang = Strings.of(context).lang
        ..city = widget.city
        ..addListener(_onCtl);
      unawaited(_ctl!.setQuery(widget.initialQuery));
      if (widget.initialTab != SearchTab.services) unawaited(_ctl!.selectTab(widget.initialTab));
      if (widget.openFilters) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _openFilters() : null);
    }
  }

  void _onCtl() {
    if (!mounted) return;
    final ctl = _ctl!;
    final total = ctl.totalOf(ctl.tab);
    if (!ctl.loading && !ctl.failed && total != null) {
      _growth = signedInGrowthOf(context);
      _searches.observe(ctl.query, total);
    }
    setState(() {});
  }

  @override
  void dispose() {
    _searches.flush(_growth);
    _debounce?.cancel();
    _ctl?.removeListener(_onCtl);
    _ctl?.dispose();
    _text.dispose();
    super.dispose();
  }

  void _changed(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) _ctl!.setQuery(v);
    });
  }

  Future<void> _openCity() async {
    final home = ShellScope.of(context).home;
    final before = home.citySlug;
    await openCityPicker(context);
    if (mounted && home.citySlug != before) await _ctl!.changeCity(home.citySlug);
  }

  Future<void> _openSort() async {
    final s = Strings.of(context);
    final picked = await showModalBottomSheet<ServiceSort>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final option in ServiceSort.values)
            ListTile(
              key: Key('search-sort-${option.wire}'),
              leading: Icon(_ctl!.sort == option ? Icons.radio_button_checked : Icons.radio_button_off),
              title: Text(_sortLabel(s, option)),
              onTap: () => Navigator.of(context).pop(option),
            ),
        ]),
      ),
    );
    if (picked != null && mounted) await _ctl!.setSort(picked);
  }

  Future<void> _openFilters() async {
    final ctl = _ctl!;
    final s = Strings.of(context);
    final picked = await showModalBottomSheet<(int?, int?, double?)>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) {
        var minText = TextEditingController(text: ctl.minPrice?.toString() ?? '');
        var maxText = TextEditingController(text: ctl.maxPrice?.toString() ?? '');
        var rating = ctl.minRating;
        var invalid = false;
        return StatefulBuilder(
          builder: (context, refresh) {
            int? parse(TextEditingController c) {
              final v = int.tryParse(c.text.trim());
              return v;
            }

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(s['srFilters'], style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 16),
                    Text(s['srFilterPrice'], style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(
                        child: TextField(
                          key: const Key('filter-min-price'),
                          controller: minText,
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          decoration: InputDecoration(labelText: s['srFilterFrom'], suffixText: '₸', border: const OutlineInputBorder()),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          key: const Key('filter-max-price'),
                          controller: maxText,
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          decoration: InputDecoration(labelText: s['srFilterTo'], suffixText: '₸', border: const OutlineInputBorder()),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 20),
                    Text(s['srFilterMinRating'], style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    Wrap(spacing: 8, children: [
                      for (final option in <(double?, String, Key)>[
                        (null, s['srFilterRatingAny'], const Key('filter-rating-any')),
                        (4.0, '4.0+', const Key('filter-rating-40')),
                        (4.5, '4.5+', const Key('filter-rating-45')),
                        (4.8, '4.8+', const Key('filter-rating-48')),
                      ])
                        ChoiceChip(
                          key: option.$3,
                          label: Text(option.$2),
                          selected: rating == option.$1,
                          onSelected: (_) => refresh(() => rating = option.$1),
                        ),
                    ]),
                    if (invalid) ...[
                      const SizedBox(height: 12),
                      Text(
                        s['srFilterInvalidRange'],
                        key: const Key('filter-error'),
                        style: TextStyle(color: Theme.of(context).colorScheme.error),
                      ),
                    ],
                    const SizedBox(height: 24),
                    Row(children: [
                      TextButton(
                        key: const Key('filter-reset'),
                        onPressed: () => refresh(() {
                          minText.clear();
                          maxText.clear();
                          rating = null;
                          invalid = false;
                        }),
                        child: Text(s['srFilterReset']),
                      ),
                      const Spacer(),
                      Flexible(
                        child: FilledButton(
                        key: const Key('filter-apply'),
                        onPressed: () {
                          final lo = parse(minText);
                          final hi = parse(maxText);
                          if (lo != null && hi != null && hi < lo) {
                            refresh(() => invalid = true);
                            return;
                          }
                          Navigator.of(context).pop((lo, hi, rating));
                        },
                        child: Text(s['srFilterApply']),
                        ),
                      ),
                    ]),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    if (picked != null && mounted) {
      await _ctl!.setFilters(minPrice: picked.$1, maxPrice: picked.$2, minRating: picked.$3);
    }
  }

  String _sortLabel(Strings s, ServiceSort o) => switch (o) {
        ServiceSort.popular => s['srSortPopular'],
        ServiceSort.priceAsc => s['srSortPriceAsc'],
        ServiceSort.priceDesc => s['srSortPriceDesc'],
        ServiceSort.rating => s['srSortRating'],
      };

  String _tabLabel(Strings s, SearchTab t, CatalogSearchController ctl) {
    final label = switch (t) {
      SearchTab.services => s['srServices'],
      SearchTab.masters => s['srMasters'],
      SearchTab.companies => s['srCompanies'],
    };
    final total = ctl.totalOf(t);
    return total == null ? label : '$label ($total)';
  }

  @override
  Widget build(BuildContext context) => AccountTheme(builder: (context) {
        final s = Strings.of(context);
        final z = ZV31.of(context);
        final ctl = _ctl!;
        final cityName = ShellScope.of(context).home.cityName;
        OutlineInputBorder border([Color? color]) => OutlineInputBorder(
              borderRadius: BorderRadius.circular(z.radiusControl),
              borderSide: color == null ? BorderSide.none : BorderSide(color: color, width: 2),
            );
        return Scaffold(
          key: const Key('search-screen'),
          body: SafeArea(
            bottom: false,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 12, 4),
                child: Row(children: [
                  ZV31IconButton(key: const Key('checkout-back'), glyph: ZV31Glyph.arrowLeft, label: s['detailsBack'], onPressed: () => Navigator.of(context).maybePop()),
                  const SizedBox(width: 4),
                  Expanded(child: Semantics(header: true, child: Text(s['srTitle'], maxLines: 1, overflow: TextOverflow.ellipsis, style: ZV31Text.title.copyWith(color: z.ink)))),
                  Flexible(
                    child: TextButton.icon(
                      key: const Key('search-city'),
                      style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                      onPressed: _openCity,
                      icon: ZV31Icon(ZV31Glyph.mapPin, size: 18, color: z.primary),
                      label: Text(cityName ?? s['city'], maxLines: 1, overflow: TextOverflow.ellipsis, style: ZV31Text.label.copyWith(color: z.ink)),
                    ),
                  ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                child: TextField(
                  key: const Key('search-input'),
                  controller: _text,
                  autofocus: true,
                  maxLength: 120,
                  textInputAction: TextInputAction.search,
                  style: ZV31Text.bodyStrong.copyWith(color: z.ink),
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: s['srHint'],
                    hintStyle: ZV31Text.body.copyWith(color: z.inkMuted),
                    filled: true,
                    fillColor: z.surfaceAlt,
                    contentPadding: const EdgeInsets.symmetric(vertical: 16),
                    border: border(),
                    enabledBorder: border(),
                    focusedBorder: border(z.primary),
                    prefixIconConstraints: const BoxConstraints(minWidth: 50, minHeight: 56),
                    prefixIcon: Center(widthFactor: 1, child: ZV31Icon(ZV31Glyph.search, size: 22, color: z.ink)),
                    suffixIcon: Row(mainAxisSize: MainAxisSize.min, children: [
                      if (_text.text.isNotEmpty)
                        ZV31IconButton(
                          key: const Key('search-clear'),
                          glyph: ZV31Glyph.close,
                          label: s['srClear'],
                          onPressed: () {
                            _text.clear();
                            _ctl!.setQuery('');
                          },
                        ),
                      if (ctl.tab == SearchTab.services)
                        IconButton(key: const Key('search-filters'), tooltip: s['srFilters'], onPressed: _openFilters, icon: ZV31Icon(ZV31Glyph.filter, size: 22, color: z.primary)),
                    ]),
                  ),
                  onChanged: _changed,
                ),
              ),
              _tabs(context, ctl),
              Expanded(child: _body(context, ctl)),
            ]),
          ),
        );
      });

  Widget _tabs(BuildContext context, CatalogSearchController ctl) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
      child: Row(spacing: 8, children: [
        for (final t in SearchTab.values)
          Semantics(
            button: true,
            selected: ctl.tab == t,
            label: _tabLabel(s, t, ctl),
            excludeSemantics: true,
            onTap: () => ctl.selectTab(t),
            child: GestureDetector(
              key: Key('search-tab-${t.name}'),
              behavior: HitTestBehavior.opaque,
              onTap: () => ctl.selectTab(t),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Center(
                  widthFactor: 1,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                    decoration: ShapeDecoration(
                      color: ctl.tab == t ? z.primarySoft : null,
                      shape: StadiumBorder(side: BorderSide(color: ctl.tab == t ? z.primary : z.controlBorder)),
                    ),
                    child: Text(_tabLabel(s, t, ctl), style: ZV31Text.label.copyWith(color: ctl.tab == t ? z.onPrimarySoft : z.ink)),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }

  Widget _body(BuildContext context, CatalogSearchController ctl) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    if (ctl.loading && !ctl.loaded) {
      return Center(key: const Key('search-loading'), child: Semantics(label: s['rvSending'], child: const CircularProgressIndicator()));
    }
    if (ctl.failed) {
      return _CenterState(icon: Icons.cloud_off_rounded, title: s['srLoadFailed'], titleKey: const Key('search-error'), action: s['retry'], actionKey: const Key('search-retry'), onAction: ctl.retry);
    }
    final items = switch (ctl.tab) {
      SearchTab.services => ctl.services.length,
      SearchTab.masters => ctl.masters.length,
      SearchTab.companies => ctl.companies.length,
    };
    final services = ctl.tab == SearchTab.services;
    // The active filters stay visible above the results, so an empty list explains itself.
    final controls = Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, children: [
      if (items > 0) Text(_foundText(s, ctl, ctl.totalOf(ctl.tab) ?? items), key: const Key('search-found'), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
      if (services && ctl.activeFilterCount > 0)
        TextButton(onPressed: _openFilters, child: Text('${s['srFilters']} • ${ctl.activeFilterCount}', style: ZV31Text.label.copyWith(color: z.primary))),
      if (services)
        TextButton(key: const Key('search-sort'), style: TextButton.styleFrom(minimumSize: const Size(48, 48)), onPressed: _openSort, child: Text(_sortLabel(s, ctl.sort), style: ZV31Text.label.copyWith(color: z.primary))),
    ]);
    if (items == 0) {
      final title = switch (ctl.tab) {
        SearchTab.services => s['srEmptyServices'],
        SearchTab.masters => s['srEmptyMasters'],
        SearchTab.companies => s['srEmptyCompanies'],
      };
      return Column(children: [
        Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: Align(alignment: Alignment.centerRight, child: controls)),
        Expanded(
          child: _CenterState(
            icon: Icons.search_off_rounded,
            title: title,
            titleKey: const Key('search-empty'),
            subtitle: s['srEmptySub'],
            action: _text.text.isEmpty ? null : s['srClear'],
            actionKey: const Key('search-empty-clear'),
            onAction: () {
              _text.clear();
              _ctl!.setQuery('');
            },
          ),
        ),
      ]);
    }
    return RefreshIndicator(
      onRefresh: ctl.reload,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          controls,
          const SizedBox(height: 4),
          for (final w in _cards(context, ctl)) ...[w, const SizedBox(height: 10)],
          if (ctl.hasMore) OutlinedButton(key: const Key('search-more'), onPressed: ctl.loading ? null : ctl.loadMore, child: Text(s['catalogMore'])),
        ],
      ),
    );
  }

  List<Widget> _cards(BuildContext context, CatalogSearchController ctl) => switch (ctl.tab) {
        SearchTab.services => [for (final item in ctl.services) SearchServiceCard(key: Key('search-service-${item.id}'), item: item, ctl: ctl, onOpen: _reportSearch)],
        SearchTab.masters => [for (final m in ctl.masters) SearchMasterCard(key: Key('search-master-${m.id}'), master: m, onTap: () {
          _reportSearch();
          openMaster(context, m.id);
        })],
        SearchTab.companies => [for (final comp in ctl.companies) SearchCompanyCard(key: Key('search-company-${comp.id}'), company: comp)],
      };
}

class _CenterState extends StatelessWidget {
  const _CenterState({required this.icon, required this.title, required this.titleKey, this.subtitle, this.action, this.actionKey, this.onAction});
  final IconData icon;
  final String title;
  final Key titleKey;
  final String? subtitle;
  final String? action;
  final Key? actionKey;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 140, height: 140, decoration: BoxDecoration(color: z.primarySoft, shape: BoxShape.circle), child: Icon(icon, color: z.primary, size: 56)),
          const SizedBox(height: 24),
          Text(title, key: titleKey, textAlign: TextAlign.center, style: ZV31Text.section.copyWith(color: z.ink)),
          if (subtitle != null) ...[const SizedBox(height: 8), Text(subtitle!, textAlign: TextAlign.center, style: ZV31Text.body.copyWith(color: z.inkMuted))],
          if (action != null) ...[const SizedBox(height: 16), FilledButton(key: actionKey, onPressed: onAction, child: Text(action!))],
        ]),
      ),
    );
  }
}

/// «Найдено 12 услуг» for the services tab (plural forms live in the strings table); other tabs keep the generic label.
String _foundText(Strings s, CatalogSearchController ctl, int n) {
  if (ctl.tab != SearchTab.services) return '${s['srFound']} $n';
  final mod10 = n % 10, mod100 = n % 100;
  final key = mod10 == 1 && mod100 != 11 ? 'srFoundSvcOne' : (mod10 >= 2 && mod10 <= 4 && (mod100 < 10 || mod100 >= 20)) ? 'srFoundSvcFew' : 'srFoundSvcMany';
  return s[key].replaceAll('{n}', '$n');
}
