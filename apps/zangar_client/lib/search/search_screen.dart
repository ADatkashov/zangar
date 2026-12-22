import 'dart:async';

import 'package:flutter/services.dart' show FilteringTextInputFormatter;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../auth/auth_guard.dart';
import '../catalog/catalog_repository.dart' show CatalogService;
import '../checkout/scope.dart' show CheckoutScope;
import '../orders/orders_widgets.dart' show GradientPill;
import '../service_details/service_details_screen.dart' show openServiceDetails;
import '../service_details/strings_details.dart' show groupedNumber, ratingLabel;
import '../shell/city_api.dart' show CitiesApi, NotConnectedCitiesApi;
import '../shell/city_picker_screen.dart' show CityPickerScreen;
import '../shell/scope.dart' show ShellScope;
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatPrice;
import 'search_api.dart';
import 'search_controller.dart';
import 'search_models.dart';

/// Ref 31: full-screen search with Services / Masters / Companies tabs. Services carry the server-side
/// sorts; the city chip reuses the existing city picker. Master and company cards are informational —
/// there are no master/company profile screens in the contract, so no fake navigation is invented.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, required this.api, this.initialQuery = '', this.city});
  final SearchApi api;
  final String initialQuery;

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
    }
  }

  void _onCtl() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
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
    final api = CheckoutScope.of(context).api;
    final citiesApi = api is CitiesApi ? api as CitiesApi : const NotConnectedCitiesApi();
    final scope = ShellScope.of(context);
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => CityPickerScreen(api: citiesApi, lang: Strings.of(context).lang, currentSlug: scope.home.data?.city.slug),
      ),
    );
    if (changed == true && mounted) {
      await scope.home.refresh();
      await _ctl!.reload();
    }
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
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final ctl = _ctl!;
    return Scaffold(
      key: const Key('search-screen'),
      backgroundColor: ZHomeColors.of(context).page,
      body: LayoutBuilder(builder: (context, box) {
        return ZHomeScale(
          unit: ZHomeScale.unitFor(box.maxWidth),
          child: Builder(builder: (context) {
            final u = context.hpx;
            final c = ZHomeColors.of(context);
            return SafeArea(
              bottom: false,
              child: Column(children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: EdgeInsets.only(left: u(16)),
                    child: IconButton(key: const Key('checkout-back'), tooltip: s['detailsBack'], onPressed: () => Navigator.of(context).maybePop(), icon: Icon(Icons.arrow_back_rounded, color: c.accent, size: u(52))),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(u(30), 0, u(30), 0),
                  child: TextField(
                    key: const Key('search-input'),
                    controller: _text,
                    autofocus: true,
                    maxLength: 120,
                    textInputAction: TextInputAction.search,
                    style: zHomeText(size: u(32), color: c.ink),
                    decoration: InputDecoration(
                      counterText: '',
                      hintText: s['srHint'],
                      hintStyle: zHomeText(size: u(32), color: c.hint),
                      prefixIcon: Icon(Icons.search_rounded, color: c.accent, size: u(48)),
                      suffixIcon: _text.text.isEmpty
                          ? null
                          : IconButton(
                              key: const Key('search-clear'),
                              tooltip: s['srClear'],
                              onPressed: () {
                                _text.clear();
                                _ctl!.setQuery('');
                              },
                              icon: Icon(Icons.close_rounded, color: c.hint, size: u(44)),
                            ),
                      filled: true,
                      fillColor: c.card,
                      contentPadding: EdgeInsets.symmetric(vertical: u(20)),
                      // The app theme's default focused ring is a heavy dark outline; the field is autofocused, so set both states
                      // explicitly: thin lavender at rest, a slightly stronger accent when focused (reference shows the thin lavender ring).
                      border: _fieldBorder(u, c.accent.withValues(alpha: 0.3), 1.5),
                      enabledBorder: _fieldBorder(u, c.accent.withValues(alpha: 0.3), 1.5),
                      focusedBorder: _fieldBorder(u, c.accent.withValues(alpha: 0.55), 1.5),
                    ),
                    onChanged: _changed,
                  ),
                ),
                SizedBox(height: u(4)),
                _tabs(context, ctl),
                _chips(context, ctl),
                Expanded(child: _body(context, ctl)),
              ]),
            );
          }),
        );
      }),
    );
  }

  OutlineInputBorder _fieldBorder(double Function(double) u, Color color, double width) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(u(52)), borderSide: BorderSide(color: color, width: width));

  Widget _tabs(BuildContext context, CatalogSearchController ctl) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: u(40)),
      child: Row(children: [
        for (final t in SearchTab.values)
          Expanded(
            child: Semantics(
              button: true,
              selected: ctl.tab == t,
              label: _tabLabel(s, t, ctl),
              excludeSemantics: true,
              child: GestureDetector(
                key: Key('search-tab-${t.name}'),
                onTap: () => ctl.selectTab(t),
                child: Container(
                  padding: EdgeInsets.only(bottom: u(14)),
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: ctl.tab == t ? c.accent : c.cardBorder, width: u(6)))),
                  child: Text(
                    _tabLabel(s, t, ctl),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: zHomeText(size: u(30), weight: ctl.tab == t ? FontWeight.w800 : FontWeight.w600, color: ctl.tab == t ? c.accent : c.hint),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }

  Widget _chips(BuildContext context, CatalogSearchController ctl) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final cityName = ShellScope.of(context).home.data?.city.name;
    Widget chip(Key key, IconData icon, String label, VoidCallback onTap) => Semantics(
          button: true,
          label: label,
          excludeSemantics: true,
          child: GestureDetector(
            key: key,
            onTap: onTap,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: u(14), vertical: u(12)),
              decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(u(44)), border: Border.all(color: c.cardBorder)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(icon, color: c.accent, size: u(34)),
                SizedBox(width: u(8)),
                Text(label, style: zHomeText(size: u(24), weight: FontWeight.w700, color: c.ink)),
                Icon(Icons.expand_more_rounded, color: c.hint, size: u(34)),
              ]),
            ),
          ),
        );
    return Padding(
      padding: EdgeInsets.fromLTRB(u(40), u(20), u(40), 0),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          chip(const Key('search-city'), Icons.location_on_outlined, cityName ?? s['city'], _openCity),
          SizedBox(width: u(12)),
          if (ctl.tab == SearchTab.services) ...[
            chip(
              const Key('search-filters'),
              Icons.tune_rounded,
              ctl.activeFilterCount == 0 ? s['srFilters'] : '${s['srFilters']} • ${ctl.activeFilterCount}',
              _openFilters,
            ),
            SizedBox(width: u(12)),
            chip(const Key('search-sort'), Icons.swap_vert_rounded, _sortLabel(s, ctl.sort), _openSort),
          ],
        ]),
      ),
    );
  }

  Widget _body(BuildContext context, CatalogSearchController ctl) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    if (ctl.loading && !ctl.loaded) {
      return Center(key: const Key('search-loading'), child: Semantics(label: s['rvSending'], child: const CircularProgressIndicator()));
    }
    if (ctl.failed) {
      return _CenterState(icon: Icons.cloud_off_rounded, title: s['srLoadFailed'], titleKey: const Key('search-error'), onRetry: ctl.retry);
    }
    final items = switch (ctl.tab) {
      SearchTab.services => ctl.services.length,
      SearchTab.masters => ctl.masters.length,
      SearchTab.companies => ctl.companies.length,
    };
    if (items == 0) {
      final title = switch (ctl.tab) {
        SearchTab.services => s['srEmptyServices'],
        SearchTab.masters => s['srEmptyMasters'],
        SearchTab.companies => s['srEmptyCompanies'],
      };
      return _CenterState(icon: Icons.search_off_rounded, title: title, titleKey: const Key('search-empty'), subtitle: s['srEmptySub']);
    }
    return RefreshIndicator(
      onRefresh: ctl.reload,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(u(40), u(20), u(40), u(40)),
        children: [
          Text(_foundText(s, ctl, ctl.totalOf(ctl.tab) ?? items), key: const Key('search-found'), style: zHomeText(size: u(30), weight: FontWeight.w700, color: c.ink)),
          SizedBox(height: u(18)),
          for (final w in _cards(context, ctl)) ...[w, SizedBox(height: u(18))],
          if (ctl.hasMore)
            GradientPill(key: const Key('search-more'), label: s['catalogMore'], compact: true, busy: ctl.loading, onPressed: ctl.loading ? null : ctl.loadMore),
        ],
      ),
    );
  }

  List<Widget> _cards(BuildContext context, CatalogSearchController ctl) => switch (ctl.tab) {
        SearchTab.services => [for (final item in ctl.services) _ServiceCard(key: Key('search-service-${item.id}'), item: item, ctl: ctl)],
        SearchTab.masters => [for (final m in ctl.masters) _MasterCard(key: Key('search-master-${m.id}'), master: m)],
        SearchTab.companies => [for (final comp in ctl.companies) _CompanyCard(key: Key('search-company-${comp.id}'), company: comp)],
      };
}

class _CenterState extends StatelessWidget {
  const _CenterState({required this.icon, required this.title, required this.titleKey, this.subtitle, this.onRetry});
  final IconData icon;
  final String title;
  final Key titleKey;
  final String? subtitle;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return Center(
      child: Padding(
        padding: EdgeInsets.all(u(60)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: c.hint, size: u(120)),
          SizedBox(height: u(20)),
          Text(title, key: titleKey, textAlign: TextAlign.center, style: zHomeText(size: u(38), weight: FontWeight.w800, color: c.ink)),
          if (subtitle != null) ...[
            SizedBox(height: u(12)),
            Text(subtitle!, textAlign: TextAlign.center, style: zHomeText(size: u(30), color: c.hint, height: 1.35)),
          ],
          if (onRetry != null) ...[SizedBox(height: u(24)), GradientPill(key: const Key('search-retry'), label: s['retry'], compact: true, onPressed: onRetry)],
        ]),
      ),
    );
  }
}

String _priceOf(Strings s, CatalogService item) => switch (item.priceType) {
      'fixed' => formatPrice(item.priceFromTenge),
      'negotiable' => s['detailsPriceNegotiable'],
      'after_diagnostics' => s['detailsPriceDiagnostics'],
      _ => '${s['priceFrom']} ${formatPrice(item.priceFromTenge)}',
    };

String _ratingOf(Strings s, double? rating, int reviewCount) =>
    rating == null ? '' : '${ratingLabel(s.lang, rating)} (${groupedNumber(reviewCount)})';

/// «Найдено 12 услуг» for the services tab (plural forms live in the strings table); other tabs keep the generic label.
String _foundText(Strings s, CatalogSearchController ctl, int n) {
  if (ctl.tab != SearchTab.services) return '${s['srFound']} $n';
  final mod10 = n % 10;
  final mod100 = n % 100;
  final key = mod10 == 1 && mod100 != 11 ? 'srFoundSvcOne' : (mod10 >= 2 && mod10 <= 4 && (mod100 < 10 || mod100 >= 20)) ? 'srFoundSvcFew' : 'srFoundSvcMany';
  return s[key].replaceAll('{n}', '$n');
}

Widget _image(String? url, String? cacheKey, double Function(double) u, ZHomeColors c) {
  final placeholder = ColoredBox(color: c.tile, child: Center(child: Icon(Icons.home_repair_service_rounded, color: c.icon, size: u(64))));
  return url == null
      ? placeholder
      : CachedNetworkImage(imageUrl: url, cacheKey: cacheKey, fit: BoxFit.cover, placeholder: (_, _) => placeholder, errorWidget: (_, _, _) => placeholder);
}

class _ServiceCard extends StatelessWidget {
  const _ServiceCard({super.key, required this.item, required this.ctl});
  final CatalogService item;
  final CatalogSearchController ctl;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final radius = BorderRadius.circular(u(36));
    return Material(
      color: c.card,
      shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: c.cardBorder)),
      child: InkWell(
        borderRadius: radius,
        onTap: () => openServiceDetails(context, item.id),
        child: Padding(
          padding: EdgeInsets.all(u(20)),
          child: Row(children: [
            SizedBox(width: u(180), height: u(180), child: ClipRRect(borderRadius: BorderRadius.circular(u(28)), child: _image(item.imageUrl, item.imageCacheKey, u, c))),
            SizedBox(width: u(24)),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(34), weight: FontWeight.w800, color: c.ink, height: 1.15)),
                if (item.description.isNotEmpty) ...[
                  SizedBox(height: u(6)),
                  Text(item.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(28), color: c.hint, height: 1.25)),
                ],
                SizedBox(height: u(10)),
                Row(children: [
                  if (item.rating != null) ...[
                    Icon(Icons.star_rounded, color: const Color(0xFFF5A623), size: u(34)),
                    SizedBox(width: u(6)),
                    Flexible(child: Text(_ratingOf(s, item.rating, item.reviewCount), maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(28), weight: FontWeight.w800, color: c.ink))),
                    SizedBox(width: u(20)),
                  ],
                  Icon(Icons.work_outline_rounded, color: c.hint, size: u(34)),
                  SizedBox(width: u(6)),
                  Flexible(child: Text(_priceOf(s, item), maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(28), weight: FontWeight.w600, color: c.ink))),
                ]),
              ]),
            ),
            Semantics(checked: item.favorite, button: true, label: s['homeFavorite'], onTap: () => AuthGuard.require(context, reasonKey: 'authGuardFavorite', action: () { ZHaptics.selection(); ctl.toggleFavorite(item.id); }), excludeSemantics: true, child: IconButton(
              key: Key('search-favorite-${item.id}'),
              tooltip: s['homeFavorite'],
              onPressed: () => AuthGuard.require(context, reasonKey: 'authGuardFavorite', action: () { ZHaptics.selection(); ctl.toggleFavorite(item.id); }),
              icon: Icon(item.favorite ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: item.favorite ? const Color(0xFFE5393B) : c.accent, size: u(52)),
            )),
          ]),
        ),
      ),
    );
  }
}

class _MasterCard extends StatelessWidget {
  const _MasterCard({super.key, required this.master});
  final CatalogMaster master;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final radius = BorderRadius.circular(u(36));
    final initials = master.name.split(' ').take(2).map((p) => p.isEmpty ? '' : p.substring(0, 1)).join();
    return Semantics(
      container: true,
      label: [master.name, if (master.specialty != null) master.specialty!, if (master.partnerName != null) master.partnerName!].join(', '),
      excludeSemantics: true,
      child: Container(
        padding: EdgeInsets.all(u(24)),
        decoration: BoxDecoration(color: c.card, borderRadius: radius, border: Border.all(color: c.cardBorder)),
        child: Row(children: [
          ClipOval(
            child: SizedBox(
              width: u(140),
              height: u(140),
              child: master.photoUrl == null
                  ? ColoredBox(color: c.tile, child: Center(child: Text(initials, style: zHomeText(size: u(52), weight: FontWeight.w800, color: c.accent))))
                  : _image(master.photoUrl, master.photoCacheKey, u, c),
            ),
          ),
          SizedBox(width: u(24)),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(master.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(34), weight: FontWeight.w800, color: c.ink))),
                if (master.verified) ...[SizedBox(width: u(8)), Icon(Icons.verified_rounded, color: c.accent, size: u(40), semanticLabel: s['rvVerified'])],
              ]),
              if (master.specialty != null) Text(master.specialty!, style: zHomeText(size: u(28), color: c.hint)),
              if (master.partnerName != null) Text(master.partnerName!, style: zHomeText(size: u(26), color: c.hint)),
              SizedBox(height: u(8)),
              Wrap(spacing: u(16), runSpacing: u(4), children: [
                if (master.rating != null)
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.star_rounded, color: const Color(0xFFF5A623), size: u(34)),
                    SizedBox(width: u(6)),
                    Text(_ratingOf(s, master.rating, master.reviewCount), style: zHomeText(size: u(28), weight: FontWeight.w800, color: c.ink)),
                  ]),
                if (master.experienceYears != null) Text(s['srExperience'].replaceAll('{n}', '${master.experienceYears}'), style: zHomeText(size: u(26), color: c.hint)),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _CompanyCard extends StatelessWidget {
  const _CompanyCard({super.key, required this.company});
  final CatalogCompany company;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final radius = BorderRadius.circular(u(36));
    return Semantics(
      container: true,
      label: '${company.name}, ${s['srServiceCount'].replaceAll('{n}', '${company.serviceCount}')}',
      excludeSemantics: true,
      child: Container(
        padding: EdgeInsets.all(u(20)),
        decoration: BoxDecoration(color: c.card, borderRadius: radius, border: Border.all(color: c.cardBorder)),
        child: Row(children: [
          SizedBox(width: u(180), height: u(180), child: ClipRRect(borderRadius: BorderRadius.circular(u(28)), child: _image(company.imageUrl, company.imageCacheKey, u, c))),
          SizedBox(width: u(24)),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(company.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(34), weight: FontWeight.w800, color: c.ink, height: 1.15)),
              SizedBox(height: u(6)),
              Text(s['srServiceCount'].replaceAll('{n}', '${company.serviceCount}'), style: zHomeText(size: u(28), color: c.hint)),
              SizedBox(height: u(8)),
              if (company.rating != null)
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.star_rounded, color: const Color(0xFFF5A623), size: u(34)),
                  SizedBox(width: u(6)),
                  Text(_ratingOf(s, company.rating, company.reviewCount), style: zHomeText(size: u(28), weight: FontWeight.w800, color: c.ink)),
                ]),
            ]),
          ),
        ]),
      ),
    );
  }
}
