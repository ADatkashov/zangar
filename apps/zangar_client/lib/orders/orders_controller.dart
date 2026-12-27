import 'dart:async';

import 'package:flutter/foundation.dart';

import 'orders_api.dart';
import 'orders_models.dart';

enum ListPhase { idle, loading, ready, failed }

class _TabState {
  List<OrderCardData> items = const [];
  String? cursor;
  ListPhase phase = ListPhase.idle;
  bool loadingMore = false;
  bool moreFailed = false;
  int total = 0;
}

/// The state of "Мои заказы": one list per tab, the search text and the counts, all from the server.
/// - the selected tab and the loaded pages survive leaving and returning to the screen (the controller lives with the shell);
/// - a refresh replaces the list with the server's answer, so a duplicate can never appear and an order that moved to another tab disappears;
/// - a slow answer for an old tab or query is dropped (sequence guard).
class OrdersController extends ChangeNotifier {
  OrdersController(this._api, {this.pollInterval = defaultPollInterval, this.pageSize = 20});

  static const defaultPollInterval = Duration(seconds: 20);

  /// The largest page the orders endpoint serves.
  static const maxPageSize = 50;

  final OrdersApi _api;
  final Duration pollInterval;
  final int pageSize;

  String lang = 'ru';
  OrdersTab _tab = OrdersTab.active;
  String _query = '';
  OrderCounts _counts = OrderCounts.zero;
  final Map<OrdersTab, _TabState> _tabs = {for (final t in OrdersTab.values) t: _TabState()};
  int _seq = 0;
  Timer? _timer;
  bool _disposed = false;
  bool _polling = false;

  OrdersTab get tab => _tab;
  String get query => _query;
  OrderCounts get counts => _counts;
  List<OrderCardData> get items => _tabs[_tab]!.items;
  ListPhase get phase => _tabs[_tab]!.phase;
  bool get loadingMore => _tabs[_tab]!.loadingMore;
  bool get moreFailed => _tabs[_tab]!.moreFailed;
  bool get hasMore => _tabs[_tab]!.cursor != null;
  int get total => _tabs[_tab]!.total;

  /// Opens the tab and loads it when it has not been loaded for the current query.
  void selectTab(OrdersTab t) {
    if (t == _tab) return;
    _tab = t;
    notifyListeners();
    final s = _tabs[t]!;
    if (s.phase == ListPhase.idle || s.phase == ListPhase.failed) unawaited(load());
  }

  /// A new search text: every tab's list is stale for it.
  void setQuery(String q) {
    final next = q.trim();
    if (next == _query) return;
    _query = next;
    for (final s in _tabs.values) {
      s.items = const [];
      s.cursor = null;
      s.phase = ListPhase.idle;
      s.moreFailed = false;
    }
    notifyListeners();
    unawaited(load());
  }

  /// First page of the current tab (a spinner/skeleton only when there is nothing to show yet).
  Future<void> load() => _fetch(_tab, silent: false);

  /// Pull-to-refresh and auto refresh: keeps what is shown until the answer arrives.
  Future<void> refresh() => _fetch(_tab, silent: true);

  Future<void> _fetch(OrdersTab t, {required bool silent}) async {
    final s = _tabs[t]!;
    final seq = ++_seq;
    final q = _query;
    if (!silent || s.phase != ListPhase.ready) {
      s.phase = ListPhase.loading;
      notifyListeners();
    }
    // A refresh re-reads as many rows as are shown (up to the server's maximum), so loaded pages are not lost and nothing is duplicated.
    final limit = silent && s.items.length > pageSize ? (s.items.length > maxPageSize ? maxPageSize : s.items.length) : pageSize;
    try {
      final page = await _api.orders(tab: t, q: q.isEmpty ? null : q, limit: limit, lang: lang);
      if (_disposed || seq != _seq || q != _query) return;
      s.items = _dedupe(page.items);
      s.cursor = page.nextCursor;
      s.total = page.total;
      s.moreFailed = false;
      s.phase = ListPhase.ready;
      _counts = page.counts;
    } on Object {
      if (_disposed || seq != _seq || q != _query) return;
      // A failed silent refresh keeps the last good list; only an empty tab shows the error.
      if (!(silent && s.items.isNotEmpty)) s.phase = ListPhase.failed;
    }
    notifyListeners();
  }

  /// Next page by the server's cursor.
  Future<void> loadMore() async {
    final s = _tabs[_tab]!;
    final cursor = s.cursor;
    if (cursor == null || s.loadingMore || s.phase != ListPhase.ready) return;
    final t = _tab;
    final q = _query;
    final seq = _seq;
    s.loadingMore = true;
    s.moreFailed = false;
    notifyListeners();
    try {
      final page = await _api.orders(tab: t, q: q.isEmpty ? null : q, cursor: cursor, limit: pageSize, lang: lang);
      if (_disposed || seq != _seq || q != _query) return;
      s.items = _dedupe([...s.items, ...page.items]);
      s.cursor = page.nextCursor;
      s.total = page.total;
      _counts = page.counts;
    } on Object {
      if (!_disposed && seq == _seq && q == _query) s.moreFailed = true;
    } finally {
      // Also when a refresh overtook this page: the flag must not stay up and block further paging.
      if (!_disposed) s.loadingMore = false;
    }
    if (!_disposed) notifyListeners();
  }

  static List<OrderCardData> _dedupe(Iterable<OrderCardData> all) {
    final seen = <String>{};
    return [for (final c in all) if (seen.add(c.id)) c];
  }

  /// Starts the periodic status refresh while the orders tab is on screen.
  void startPolling() {
    _timer?.cancel();
    if (pollInterval == Duration.zero) return;
    _timer = Timer.periodic(pollInterval, (_) async {
      if (_polling) return;
      _polling = true;
      try {
        await refresh();
      } finally {
        _polling = false;
      }
    });
  }

  void stopPolling() {
    _timer?.cancel();
    _timer = null;
  }

  /// Called after the user changed something elsewhere (placed, cancelled, rated an order).
  void invalidate() => unawaited(sync());

  /// [invalidate] that completes when the shown tab has been re-read (realtime signals).
  Future<void> sync() async {
    final current = _tabs[_tab]!.phase != ListPhase.idle ? refresh() : null;
    for (final t in OrdersTab.values) {
      // The other tabs are re-read when opened.
      if (t != _tab && _tabs[t]!.phase == ListPhase.ready) _tabs[t]!.phase = ListPhase.idle;
    }
    await current;
  }

  /// Sign-out: the next account must never see this account's orders.
  void clear() {
    stopPolling();
    _seq++;
    _query = '';
    _tab = OrdersTab.active;
    _counts = OrderCounts.zero;
    for (final s in _tabs.values) {
      s.items = const [];
      s.cursor = null;
      s.phase = ListPhase.idle;
      s.loadingMore = false;
      s.moreFailed = false;
      s.total = 0;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}

/// The state of one order's history screen: the server's detail, refreshed while it is open, plus the customer's actions.
class OrderDetailController extends ChangeNotifier {
  OrderDetailController(this._api, this.orderId, {this.pollInterval = defaultPollInterval});

  static const defaultPollInterval = Duration(seconds: 15);

  final OrdersApi _api;
  final String orderId;
  final Duration pollInterval;

  String lang = 'ru';
  OrderDetailData? detail;
  bool loading = true;
  bool notFound = false;
  bool failed = false;
  bool busy = false;
  Timer? _timer;
  bool _disposed = false;
  int _seq = 0;

  Future<void> load({bool silent = false}) async {
    final seq = ++_seq; // an older, slower answer never replaces a newer one
    if (!silent) {
      loading = detail == null;
      failed = false;
      notifyListeners();
    }
    try {
      final next = await _api.orderDetail(orderId, lang: lang);
      if (_disposed || seq != _seq) return;
      detail = next;
      notFound = false;
      failed = false;
    } on Object catch (e) {
      if (_disposed || seq != _seq) return;
      if (_status(e) == 404) {
        notFound = true;
      } else if (detail == null) {
        failed = true;
      }
    }
    loading = false;
    if (!_disposed) notifyListeners();
  }

  void startPolling() {
    _timer?.cancel();
    if (pollInterval == Duration.zero) return;
    _timer = Timer.periodic(pollInterval, (_) {
      if (!busy) unawaited(load(silent: true));
    });
  }

  /// Runs one customer action; the server decides if it is still allowed. Returns null on success, else the error.
  Future<Object?> act(Future<void> Function() action) async {
    if (busy) return const _Busy();
    busy = true;
    notifyListeners();
    Object? error;
    try {
      await action();
    } on Object catch (e) {
      error = e;
    }
    busy = false;
    if (!_disposed) {
      notifyListeners();
      await load(silent: true);
    }
    return error;
  }

  static int? _status(Object e) {
    try {
      return (e as dynamic).status as int?;
    } on Object {
      return null;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}

class _Busy {
  const _Busy();
}
