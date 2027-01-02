import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';

import '../checkout/location.dart';

/// Search state of the «Красота» catalog. Every list comes from the server; a late answer of an older search is dropped.
class CatalogController extends ChangeNotifier {
  CatalogController(this.api, this.location);

  final ClientBeautyApi api;
  final LocationSource location;

  List<BeautyCategory> categories = const [];
  List<SalonCard> salons = const [];
  int total = 0;
  bool loading = true;
  bool loadingMore = false;
  bool hasNext = false;
  BeautyException? error;

  String query = '';
  String? categoryId;
  String sort = 'rating';
  bool availableToday = false;
  double? latitude;
  double? longitude;

  String? _city;
  String _lang = 'ru';
  int _page = 0;
  int _seq = 0;
  bool _disposed = false;
  Timer? _debounce;

  /// Starts (or restarts) the catalog for a language and city.
  Future<void> open(String lang, String? city) async {
    if (lang == _lang && city == _city && _page == 0 && salons.isNotEmpty) return;
    _lang = lang;
    _city = city;
    unawaited(loadCategories());
    await search();
  }

  Future<void> loadCategories() async {
    try {
      final list = await api.categories(_lang);
      if (_disposed) return;
      categories = list;
      notifyListeners();
    } on BeautyException {
      // The tiles are a shortcut; the list and its error state stay usable without them.
    }
  }

  Future<SalonPage> _request(int page) => api.salons(
        city: _city,
        categoryId: categoryId,
        query: query,
        sort: sort,
        latitude: latitude,
        longitude: longitude,
        availableToday: availableToday,
        page: page,
      );

  Future<void> search() async {
    final seq = ++_seq;
    loading = true;
    loadingMore = false;
    error = null;
    notifyListeners();
    try {
      final result = await _request(0);
      if (_disposed || seq != _seq) return;
      salons = result.items;
      total = result.total;
      hasNext = result.hasNext;
      _page = 0;
    } on BeautyException catch (e) {
      if (_disposed || seq != _seq) return;
      salons = const [];
      error = e;
    }
    loading = false;
    notifyListeners();
  }

  Future<void> loadMore() async {
    if (loading || loadingMore || !hasNext) return;
    final seq = _seq;
    loadingMore = true;
    notifyListeners();
    try {
      final result = await _request(_page + 1);
      if (_disposed || seq != _seq) return;
      _page++;
      salons = [...salons, ...result.items];
      hasNext = result.hasNext;
    } on BeautyException {
      // A later scroll retries.
    }
    if (_disposed || seq != _seq) return;
    loadingMore = false;
    notifyListeners();
  }

  void setQuery(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (text.trim() == query) return;
      query = text.trim();
      search();
    });
  }

  void setCategory(String? id) {
    categoryId = id;
    search();
  }

  void setFilters({String? sort, bool? availableToday}) {
    this.sort = sort ?? this.sort;
    this.availableToday = availableToday ?? this.availableToday;
    search();
  }

  /// "Nearby": asks the phone's position once. False when it cannot be had (nothing changes then).
  Future<bool> sortByDistance() async {
    if (latitude == null) {
      final fix = await location.readSafely();
      if (_disposed) return false;
      if (fix.problemIn(null) != null) return false;
      latitude = fix.latitude;
      longitude = fix.longitude;
    }
    setFilters(sort: 'distance');
    return true;
  }

  @override
  void dispose() {
    _disposed = true;
    _debounce?.cancel();
    super.dispose();
  }
}
