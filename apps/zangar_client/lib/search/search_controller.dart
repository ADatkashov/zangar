import 'package:flutter/foundation.dart';

import '../catalog/catalog_repository.dart' show CatalogService;
import 'search_api.dart';
import 'search_models.dart';

enum SearchTab { services, masters, companies }

/// Server-side service sorts (`GET /api/v1/me/catalog/services?sort=`); the wire names are the API contract.
enum ServiceSort {
  popular('popular'),
  priceAsc('price_asc'),
  priceDesc('price_desc'),
  rating('rating');

  const ServiceSort(this.wire);
  final String wire;
}

class _TabState {
  bool loaded = false;
  bool loading = false;
  bool failed = false;
  bool hasMore = false;
  int total = 0;
  int page = 0;
}

/// Full-screen search state (ref 31): three tabs over three server lists, services with a server-side sort.
/// A new query, tab or sort resets the affected lists; stale answers are dropped by a sequence guard.
class CatalogSearchController extends ChangeNotifier {
  CatalogSearchController(this._api);

  final SearchApi _api;

  String lang = 'ru';
  String? city;
  String query = '';
  SearchTab tab = SearchTab.services;
  ServiceSort sort = ServiceSort.popular;

  /// Services price/rating filters (ref 31 «Фильтры» chip); null = unbounded.
  int? minPrice;
  int? maxPrice;
  double? minRating;

  /// How many filters are currently applied (for the chip label).
  int get activeFilterCount => (minPrice == null ? 0 : 1) + (maxPrice == null ? 0 : 1) + (minRating == null ? 0 : 1);

  final List<CatalogService> _services = [];
  final List<CatalogMaster> _masters = [];
  final List<CatalogCompany> _companies = [];
  final Map<SearchTab, _TabState> _tabs = {for (final t in SearchTab.values) t: _TabState()};
  int _seq = 0;
  bool _disposed = false;
  bool favoriteFailed = false;

  List<CatalogService> get services => _services;
  List<CatalogMaster> get masters => _masters;
  List<CatalogCompany> get companies => _companies;
  _TabState get _current => _tabs[tab]!;
  bool get loading => _current.loading;
  bool get failed => _current.failed;
  bool get loaded => _current.loaded;
  bool get hasMore => _current.hasMore;
  int? totalOf(SearchTab t) => _tabs[t]!.loaded ? _tabs[t]!.total : null;

  void _touch() {
    if (!_disposed) notifyListeners();
  }

  void _reset(SearchTab t) {
    _tabs[t] = _TabState();
    switch (t) {
      case SearchTab.services:
        _services.clear();
      case SearchTab.masters:
        _masters.clear();
      case SearchTab.companies:
        _companies.clear();
    }
  }

  Future<void> setQuery(String q) async {
    final next = q.trim();
    if (next == query && _tabs[tab]!.loaded) return;
    query = next;
    for (final t in SearchTab.values) {
      _reset(t);
    }
    await _load(tab, append: false);
  }

  Future<void> selectTab(SearchTab t) async {
    if (t == tab) return;
    tab = t;
    _touch();
    if (!_tabs[t]!.loaded) await _load(t, append: false);
  }

  Future<void> setSort(ServiceSort s) async {
    if (s == sort) return;
    sort = s;
    _reset(SearchTab.services);
    if (tab == SearchTab.services) {
      await _load(SearchTab.services, append: false);
    } else {
      _touch();
    }
  }

  /// Applies (or clears) the services price/rating filters; the services list restarts.
  Future<void> setFilters({int? minPrice, int? maxPrice, double? minRating}) async {
    if (minPrice == this.minPrice && maxPrice == this.maxPrice && minRating == this.minRating) return;
    this.minPrice = minPrice;
    this.maxPrice = maxPrice;
    this.minRating = minRating;
    _reset(SearchTab.services);
    if (tab == SearchTab.services) {
      await _load(SearchTab.services, append: false);
    } else {
      _touch();
    }
  }

  Future<void> loadMore() async {
    final st = _current;
    if (st.loading || !st.hasMore) return;
    await _load(tab, append: true);
  }

  Future<void> retry() async {
    _current.loaded = false;
    await _load(tab, append: false);
  }

  /// Reloads the current tab from page zero.
  Future<void> reload() async {
    _reset(tab);
    await _load(tab, append: false);
  }

  /// Another city: what every tab holds is stale, and the current one loads again from page zero.
  Future<void> changeCity(String? slug) async {
    city = slug;
    SearchTab.values.forEach(_reset);
    await reload();
  }

  /// Optimistic favourite toggle on a services-tab card; a refusal flips it back.
  Future<void> toggleFavorite(String serviceId) async {
    final i = _services.indexWhere((s) => s.id == serviceId);
    if (i < 0) return;
    final before = _services[i];
    final next = before.withFavorite(!before.favorite);
    _services[i] = next;
    favoriteFailed = false;
    _touch();
    try {
      await _api.setFavorite(serviceId, next.favorite);
    } on Object {
      final at = _services.indexWhere((s) => s.id == serviceId);
      if (at >= 0) _services[at] = before;
      favoriteFailed = true;
      _touch();
    }
  }

  void ackFavoriteFailure() => favoriteFailed = false;

  Future<void> _load(SearchTab t, {required bool append}) async {
    final st = _tabs[t]!;
    final seq = ++_seq;
    final q = query;
    st.loading = true;
    _touch();
    try {
      switch (t) {
        case SearchTab.services:
          final page = await _api.searchServices(lang: lang, city: city, query: q, sort: sort.wire, page: append ? st.page : 0, minPrice: minPrice, maxPrice: maxPrice, minRating: minRating);
          if (_disposed || seq != _seq || q != query) return;
          if (!append) _services.clear();
          _services.addAll(page.items);
          st.total = page.total ?? page.items.length;
          st.hasMore = page.hasMore;
        case SearchTab.masters:
          final page = await _api.searchMasters(lang: lang, city: city, query: q, page: append ? st.page : 0);
          if (_disposed || seq != _seq || q != query) return;
          if (!append) _masters.clear();
          _masters.addAll(page.items);
          st.total = page.total;
          st.hasMore = page.hasMore;
        case SearchTab.companies:
          final page = await _api.searchCompanies(city: city, query: q, page: append ? st.page : 0);
          if (_disposed || seq != _seq || q != query) return;
          if (!append) _companies.clear();
          _companies.addAll(page.items);
          st.total = page.total;
          st.hasMore = page.hasMore;
      }
      st.page = (append ? st.page : 0) + 1;
      st.loaded = true;
      st.failed = false;
    } on Object {
      if (_disposed || seq != _seq || q != query) return;
      st.failed = !append || (st.loaded && _isEmpty(t));
    } finally {
      st.loading = false;
      _touch();
    }
  }

  bool _isEmpty(SearchTab t) => switch (t) {
        SearchTab.services => _services.isEmpty,
        SearchTab.masters => _masters.isEmpty,
        SearchTab.companies => _companies.isEmpty,
      };

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
