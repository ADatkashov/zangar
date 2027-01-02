import 'dart:async';

import 'package:flutter/foundation.dart';

import '../booking/models.dart';
import 'catalog_repository.dart';

class CatalogController extends ChangeNotifier {
  CatalogController(this._repository);

  final CatalogRepository? _repository;
  Timer? _debounce;
  int _revision = 0;
  int _nextPage = 0;
  String? _language;
  String? _city;
  String _query = '';
  String? _category;
  bool _disposed = false;

  String? get category => _category;
  String get query => _query;

  /// A chosen category or a search shows concrete services; with neither, the list of categories is shown.
  bool get servicesMode => _category != null || _query.isNotEmpty;
  String? resolvedCity;
  List<CatalogFilter> filters = const [];
  List<CatalogCategory> items = const [];
  List<CatalogService> services = const [];
  int? total;
  bool loading = true;
  bool hasMore = false;
  Object? error;

  void configure({required String language, String? city}) {
    if (_language == language && _city == city) return;
    _language = language;
    _city = city;
    filters = const [];
    resolvedCity = null;
    unawaited(_reset());
  }

  void search(String value) {
    final query = value.trim();
    if (_query == query) return;
    _query = query;
    unawaited(_reset(wait: query.isNotEmpty));
  }

  void select(String? value) {
    if (_category == value) return;
    _category = value;
    unawaited(_reset());
  }

  /// Sets the category and the search text together (one reload), e.g. when Home sends the user to a category.
  void apply({String? category, String query = ''}) {
    final text = query.trim();
    if (_category == category && _query == text) return;
    _category = category;
    _query = text;
    unawaited(_reset());
  }

  /// Keeps a favourite tap visible in the loaded list without another request.
  void markFavorite(String id, bool favorite) {
    if (!services.any((s) => s.id == id)) return;
    services = List.unmodifiable([
      for (final s in services) s.id == id ? s.withFavorite(favorite) : s,
    ]);
    notifyListeners();
  }

  Future<void> refresh() => _reset();

  Future<void> retry() => _nextPage == 0 ? refresh() : _load(_revision);

  void loadMore() {
    if (hasMore && !loading && error == null) unawaited(_load(_revision));
  }

  Future<void> _reset({bool wait = false}) async {
    _debounce?.cancel();
    final revision = ++_revision;
    _nextPage = 0;
    items = const [];
    services = const [];
    total = null;
    error = null;
    hasMore = false;
    loading = true;
    notifyListeners();
    if (wait) {
      _debounce = Timer(
        const Duration(milliseconds: 300),
        () => _load(revision),
      );
    } else {
      await _load(revision);
    }
  }

  Future<void> _load(int revision) async {
    final language = _language;
    if (language == null || _disposed || revision != _revision) return;
    error = null;
    loading = true;
    notifyListeners();
    try {
      final repository =
          _repository ?? (throw const ContractUnavailable('catalog'));
      if (servicesMode) {
        if (filters.isEmpty) {
          // The category chips come with the category list; a screen opened on a category or a search needs them too.
          final base = await repository.categoryPage(
            language: language,
            city: _city,
            query: '',
            page: 0,
          );
          if (_disposed || revision != _revision) return;
          resolvedCity = base.city;
          filters = base.filters;
        }
        if (_category != null &&
            !filters.any((filter) => filter.id == _category)) {
          _category = null;
          await _reset();
          return;
        }
        final data = await repository.servicePage(
          language: language,
          city: _city,
          query: _query,
          category: _category,
          page: _nextPage,
        );
        if (_disposed || revision != _revision) return;
        resolvedCity = data.city;
        total = data.total;
        services = List.unmodifiable([...services, ...data.items]);
        hasMore = data.hasMore;
        _nextPage++;
      } else {
        final data = await repository.categoryPage(
          language: language,
          city: _city,
          query: _query,
          category: _category,
          page: _nextPage,
        );
        if (_disposed || revision != _revision) return;
        resolvedCity = data.city;
        filters = data.filters;
        items = List.unmodifiable([...items, ...data.items]);
        hasMore = data.hasMore;
        _nextPage++;
      }
    } on Object catch (failure) {
      if (_disposed || revision != _revision) return;
      error = failure;
    } finally {
      if (!_disposed && revision == _revision) {
        loading = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _debounce?.cancel();
    super.dispose();
  }
}
