import 'dart:async';

import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../shell/control_destination.dart';
import '../catalog/catalog_api.dart';
import '../orders/orders_api.dart';
import '../orders/orders_page_api.dart';
import '../realtime/live.dart';
import 'localization/wire_strings.dart';
import 'order_detail_screen.dart';
import 'orders_header.dart';
import 'orders_monitor_head.dart';
import 'orders_map_view.dart';
import 'orders_pager.dart';
import 'orders_rows_views.dart';
import 'orders_server_filters.dart';
import 'paged_view.dart' show LoadFailure;
import 'strings.dart';

/// Orders monitoring on the server-paged list (slots 036-038): search, status, city, service, period and the problem flag are
/// query parameters of `GET /control/orders`; the pager and the counters are the server's. The map view and the detail screen
/// still read the full order DTO of [api].
class OrdersPagedView extends StatefulWidget {
  const OrdersPagedView({super.key, required this.pageApi, required this.api, this.catalog});

  final OrdersPageApi pageApi;
  final ControlOrdersApi api;

  /// Cities and services for the filters; omitted filters are simply not offered.
  final CatalogApi? catalog;

  @override
  State<OrdersPagedView> createState() => _OrdersPagedViewState();
}

class _OrdersPagedViewState extends State<OrdersPagedView> {
  OrderRowsPage? _data;
  DateTime? _updatedAt;
  Object? _error;
  OrderServerFilters _filters = const OrderServerFilters();
  int _page = 0;
  int _size = orderPageSizes.first;
  int _generation = 0;
  bool _mapView = false;
  bool _opening = false;
  Timer? _debounce;
  Future<List<ControlOrder>>? _legacy;
  Map<String, String> _cities = const {};
  Map<String, String> _services = const {};
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
    unawaited(_loadDictionaries());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadDictionaries() async {
    final catalog = widget.catalog;
    if (catalog == null) return;
    try {
      final cities = await catalog.cities('ru');
      if (mounted) setState(() => _cities = {for (final c in cities) c.slug: c.name});
    } on Object {
      // the filter is simply not offered
    }
    try {
      final services = await catalog.services();
      if (mounted) setState(() => _services = {for (final c in services) c.id: c.title});
    } on Object {
      // the filter is simply not offered
    }
  }

  Future<void> _load({bool reload = false}) async {
    final generation = ++_generation;
    if (reload) _legacy = null;
    setState(() {
      _error = null;
      _data = null;
    });
    try {
      final result = await _read();
      if (!mounted || generation != _generation) return;
      final pages = orderPageCount(result.total, _size);
      if (_page >= pages) {
        _page = pages - 1;
        await _load();
        return;
      }
      setState(() {
        _data = result;
        _updatedAt = DateTime.now();
      });
    } on Object catch (e) {
      if (mounted && generation == _generation) setState(() => _error = e);
    }
  }

  Future<OrderRowsPage> _read() {
    final f = _filters;
    return widget.pageApi.page(
      status: f.status,
      city: f.city,
      offerId: f.offerId,
      from: f.from,
      to: f.to,
      problem: f.problem ? true : null,
      query: f.query,
      group: f.group,
      page: _page + 1,
      size: _size,
    );
  }

  /// Page, filters and scroll stay; only the rows, counters and the map points are read again.
  Future<void> _refreshLive() async {
    if (_data == null && _error == null) return;
    final generation = _generation;
    await Future.wait([
      silently(_read, (result) {
        if (!mounted || generation != _generation) return;
        if (_page >= orderPageCount(result.total, _size)) {
          unawaited(_load());
          return;
        }
        setState(() {
          _data = result;
          _error = null;
          _updatedAt = DateTime.now();
        });
      }),
      if (_legacy != null)
        silently(widget.api.list, (orders) {
          if (mounted && generation == _generation) setState(() => _legacy = SynchronousFuture(orders));
        }),
    ]);
  }

  void _apply(OrderServerFilters next) {
    _filters = next;
    _page = 0;
    _load();
  }

  void _onSearch(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => _apply(_filters.copyWith(query: v.trim())));
  }

  /// Tabs over the same query parameters: completed is one status, problems a flag, the rest are status groups.
  void _segment(String id) => _apply(switch (id) {
    'completed' => _filters.copyWith(status: 'completed', group: null, problem: false),
    'problems' => _filters.copyWith(status: null, group: null, problem: true),
    'all' => _filters.copyWith(status: null, group: null, problem: false),
    _ => _filters.copyWith(status: null, group: id, problem: false),
  });

  String get _selectedSegment {
    final f = _filters;
    if (f.problem) return 'problems';
    if (f.group != null) return f.group!;
    return f.status == 'completed' ? 'completed' : (f.status == null ? 'all' : '');
  }

  OrderExtrasApi? get _extrasApi {
    final Object api = widget.pageApi;
    return api is OrderExtrasApi ? api : null;
  }

  Future<void> _open(OrderRowDto row) async {
    if (_opening) return;
    setState(() => _opening = true);
    ControlOrder? full;
    try {
      final all = await (_legacy ??= widget.api.list());
      for (final o in all) {
        if (o.id == row.id) full = o;
      }
    } on Object {
      _legacy = null;
    }
    if (!mounted) return;
    setState(() => _opening = false);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(settings: ControlDestination.orderRoute((full ?? row.toOrder()).id), builder: (_) => OrderDetailScreen(order: full ?? row.toOrder(), api: widget.api, extrasApi: _extrasApi)),
    );
  }

  Widget _body(Strings s, WireStrings w) {
    final error = _error;
    if (error != null) return LoadFailure(key: const Key('orders-failed'), error: error, onRetry: () => _load(reload: true));
    final data = _data;
    if (data == null) {
      return ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [for (var i = 0; i < 5; i++) const Padding(padding: EdgeInsets.only(bottom: 10), child: ZSkeleton(height: 84))],
      );
    }
    if (_mapView) {
      return FutureBuilder<List<ControlOrder>>(
        key: const Key('orders-map-load'),
        future: _legacy ??= widget.api.list(),
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snap.hasError) {
            return LoadFailure(error: snap.error!, onRetry: () => setState(() => _legacy = null));
          }
          // The map shows every active order, filtered by its own panel, not only the current list page.
          return OrdersMapView(orders: snap.requireData, cities: _cities, onOpen: (o) => Navigator.of(context).push(MaterialPageRoute<void>(settings: ControlDestination.orderRoute(o.id), builder: (_) => OrderDetailScreen(order: o, api: widget.api, extrasApi: _extrasApi))));
        },
      );
    }
    if (data.items.isEmpty) {
      return ZStateView(key: const Key('orders-empty'), icon: Icons.inbox_outlined, title: s['ordersEmptyTitle'], message: s['ordersEmptyBody']);
    }
    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => _load(reload: true),
            child: LayoutBuilder(
              builder: (context, bounds) => bounds.maxWidth >= 960
                  ? OrderRowsTable(rows: data.items, onOpen: _open)
                  : OrderRowsCards(rows: data.items, onOpen: _open),
            ),
          ),
        ),
        OrdersPager(
          total: data.total,
          page: _page,
          size: _size,
          onPage: (p) {
            _page = p;
            _load();
          },
          onSize: (n) {
            _size = n;
            _page = 0;
            _load();
          },
        ),
      ],
    );
  }

  Widget _viewSwitch(Strings s) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconButton(
        key: const Key('ord-view-list'),
        tooltip: s['ordViewList'],
        isSelected: !_mapView,
        onPressed: () => setState(() => _mapView = false),
        icon: const Icon(Icons.view_list_outlined),
        selectedIcon: const Icon(Icons.view_list),
      ),
      IconButton(
        key: const Key('ord-view-map'),
        tooltip: s['ordViewMap'],
        isSelected: _mapView,
        onPressed: () => setState(() => _mapView = true),
        icon: const Icon(Icons.map_outlined),
        selectedIcon: const Icon(Icons.map),
      ),
    ],
  );

  Widget _searchField(WireStrings w) => TextField(
    key: const Key('orders-search'),
    controller: _search,
    maxLength: 120,
    onChanged: _onSearch,
    decoration: InputDecoration(hintText: w['ordSearchHint'], prefixIcon: const Icon(Icons.search), isDense: true, counterText: ''),
  );

  /// Header, tiles, tabs and filters. The map view has its own filter panel, so it only keeps the header.
  List<Widget> _head(Strings s, WireStrings w, {required bool wide}) {
    final filters = OrdersServerFilterBar(
      filters: _filters,
      onChanged: _apply,
      cities: _cities,
      services: _services,
      padding: wide ? EdgeInsets.zero : const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.sm),
    );
    const side = EdgeInsets.symmetric(horizontal: ZSpace.md);
    return [
      OrdersHeader(onRefresh: () => _load(reload: true), updatedAt: _updatedAt, actions: [_viewSwitch(s)]),
      if (!_mapView) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, 0),
          child: OrdersMonitorTiles(data: _data, filtered: _filters.active),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, ZSpace.sm),
          child: OrdersMonitorTabs(data: _data, selected: _selectedSegment, filtered: _filters.active, onSelect: _segment),
        ),
        if (wide)
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.sm),
            child: Row(
              children: [
                Expanded(child: _searchField(w)),
                const SizedBox(width: ZSpace.sm),
                Flexible(flex: 2, child: filters),
              ],
            ),
          )
        else ...[
          Padding(padding: side.copyWith(bottom: ZSpace.sm), child: _searchField(w)),
          filters,
        ],
      ],
      if (_opening) const LinearProgressIndicator(minHeight: 2),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final w = WireStrings.of(context);
    return RealtimeRefresh(topics: LiveTopics.orders, onRefresh: _refreshLive, child: _screen(s, w));
  }

  Widget _screen(Strings s, WireStrings w) {
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, bounds) {
          final wide = bounds.maxWidth >= 1100;
          // Short or large-text screens: the head scrolls away with the list instead of squeezing it.
          final scrollAll = !_mapView && (bounds.maxHeight < 800 || MediaQuery.textScalerOf(context).scale(16) > 22);
          if (scrollAll) {
            return NestedScrollView(
              headerSliverBuilder: (context, _) => [
                SliverToBoxAdapter(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _head(s, w, wide: wide)),
                ),
              ],
              body: _body(s, w),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [..._head(s, w, wide: wide), Expanded(child: _body(s, w))],
          );
        },
      ),
    );
  }
}
