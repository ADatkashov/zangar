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
  String? resolvedCity;
  List<CatalogFilter> filters = const [];
  List<CatalogCategory> items = const [];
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
      final data =
          await (_repository ?? (throw const ContractUnavailable('catalog')))
              .categoryPage(
                language: language,
                city: _city,
                query: _query,
                category: _category,
                page: _nextPage,
              );
      if (_disposed || revision != _revision) return;
      resolvedCity = data.city;
      filters = data.filters;
      if (_category != null &&
          !filters.any((filter) => filter.id == _category)) {
        _category = null;
        await _reset();
        return;
      }
      items = List.unmodifiable([...items, ...data.items]);
      hasMore = data.hasMore;
      _nextPage++;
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
