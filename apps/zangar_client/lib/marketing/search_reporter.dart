import 'growth_api.dart';

/// `search_performed` once per search the customer actually settled on, not once per typed letter: the latest answered
/// query is kept in memory and reported when the customer acts on it or leaves. The query itself is never sent.
class SearchReporter {
  SearchReporter({this.service = homeServicesDirection});

  /// The direction whose catalog is searched.
  final String service;

  ({String query, int count, String? category})? _pending;
  String? _sent;

  /// The server answered [query] with [count] results.
  void observe(String query, int count, {String? category}) {
    if (query.isEmpty) return;
    _pending = (query: query, count: count, category: category);
  }

  /// Forgets the current search: another screen takes it over and reports it.
  void discard() => _pending = null;

  /// [api] is null for guests.
  void flush(GrowthApi? api) {
    final p = _pending;
    _pending = null;
    if (p == null || api == null) return;
    final seen = '${p.category}\n${p.query}';
    if (seen == _sent) return;
    _sent = seen;
    reportMarketingEvent(api, 'search_performed', dedupeKey: marketingEventKey('search'), service: service, props: {'results_count': p.count, 'category': ?p.category});
  }
}
