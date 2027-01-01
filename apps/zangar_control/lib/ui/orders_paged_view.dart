import 'dart:async';

import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../shell/control_destination.dart';
import '../catalog/catalog_api.dart';
import '../order_actions/order_actions_api.dart';
import '../orders/orders_api.dart';
import '../orders/orders_page_api.dart';
import '../realtime/live.dart';
import '../shell/shell_layout.dart';
import 'localization/wire_strings.dart';
import 'order_detail_screen.dart';
import 'orders_header.dart';
import 'orders_monitor_head.dart';
import 'orders_map_view.dart';
import 'order_v31.dart';
import 'orders_pager.dart';
import 'orders_pager_v31.dart';
import 'orders_problem_phone.dart';
import 'orders_problem_views.dart';
import 'orders_side_panel.dart';
import 'orders_rows_views.dart';
import 'orders_server_filters.dart';
import 'orders_toolbar.dart';
import 'v2_list.dart';
import 'paged_view.dart' show LoadFailure;
import 'strings.dart';

/// Orders monitoring on the server-paged list (slots 036-038): search, status, city, service, period and the problem flag are
/// query parameters of `GET /control/orders`; the pager and the counters are the server's. The map view and the detail screen
/// still read the full order DTO of [api].
class OrdersPagedView extends StatefulWidget {
  const OrdersPagedView({super.key, required this.pageApi, required this.api, this.catalog, this.problemsOnly = false});
  final bool problemsOnly;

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
  late OrderServerFilters _filters = widget.problemsOnly
      ? const OrderServerFilters().copyWith(problem: true)
      : const OrderServerFilters();
  int _page = 0;
  int _size = orderPageSizes.first;
  int _generation = 0;
  bool _mapView = false;
  bool _filtersOpen = false;
  bool _opening = false;
  bool _searchOpen = false;
  String? _selected;
  late final OrderActionsApi? _actions = orderActionsOf(widget.api);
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
          if (mounted && generation == _generation) {
            setState(() {
              _legacy = SynchronousFuture(orders);
            });
          }
        }),
    ]);
  }

  void _apply(OrderServerFilters next) {
    // The problem queue stays one whatever the filters are reset to.
    _filters = widget.problemsOnly ? next.copyWith(problem: true, status: null, group: null) : next;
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

  Future<void> _open(OrderRowDto row, [String tab = 'overview']) async {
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
      MaterialPageRoute<void>(
        settings: ControlDestination.orderRoute((full ?? row.toOrder()).id),
        builder: (_) =>
            OrderDetailScreen(order: full ?? row.toOrder(), api: widget.api, extrasApi: _extrasApi, initialTab: tab),
      ),
    );
  }

  /// The problem queue of a phone has its own frame (127:251964).
  bool _phoneQueue(BuildContext context) => widget.problemsOnly && MediaQuery.sizeOf(context).width < 600;

  void _setPage(int page) {
    _page = page;
    _load();
  }

  void _setSize(int size) {
    _size = size;
    _page = 0;
    _load();
  }

  Widget _body(Strings s, WireStrings w) {
    final error = _error;
    if (error != null) {
      return LoadFailure(key: const Key('orders-failed'), error: error, onRetry: () => _load(reload: true));
    }
    final data = _data;
    if (data == null) {
      return ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          for (var i = 0; i < 5; i++) const Padding(padding: EdgeInsets.only(bottom: 10), child: ZSkeleton(height: 84)),
        ],
      );
    }
    if (_mapView) {
      return FutureBuilder<List<ControlOrder>>(
        key: const Key('orders-map-load'),
        future: _legacy ??= widget.api.list(),
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snap.hasError) {
            return LoadFailure(
              error: snap.error!,
              onRetry: () => setState(() {
                _legacy = null;
              }),
            );
          }
          // The map shows every active order, filtered by its own panel, not only the current list page.
          return OrdersMapView(
            orders: snap.requireData,
            cities: _cities,
            onOpen: (o) => Navigator.of(context).push(
              MaterialPageRoute<void>(
                settings: ControlDestination.orderRoute(o.id),
                builder: (_) => OrderDetailScreen(order: o, api: widget.api, extrasApi: _extrasApi),
              ),
            ),
          );
        },
      );
    }
    if (_phoneQueue(context)) {
      // Built below the V3.1 theme, which the state's own context does not have.
      return Builder(
        builder: (context) => RefreshIndicator(
          onRefresh: () => _load(reload: true),
          child: ProblemPhoneList(
            data: data,
            page: _page,
            size: _size,
            onOpen: _open,
            onPage: _setPage,
            onSize: _setSize,
            note: _updated(context),
          ),
        ),
      );
    }
    if (data.items.isEmpty) {
      return ZStateView(
        key: const Key('orders-empty'),
        icon: Icons.inbox_outlined,
        title: s['ordersEmptyTitle'],
        message: s['ordersEmptyBody'],
      );
    }
    return LayoutBuilder(
      builder: (context, bounds) {
        final wide = bounds.maxWidth >= 880;
        final split = bounds.maxWidth >= 1000 && MediaQuery.textScalerOf(context).scale(16) <= 20;
        final row = split ? data.items.where((r) => r.id == _selected).firstOrNull : null;
        // The problem tab on a wide screen: cards, the chosen order and its progress (Figma 127:246004).
        final problems = split && _filters.problem;
        final list = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => _load(reload: true),
                child: problems
                    ? OrderProblemList(
                        rows: data.items,
                        selected: row?.id,
                        onSelect: (r) => setState(() => _selected = r.id),
                      )
                    : wide
                    ? OrderRowsTable(
                        rows: data.items,
                        selected: row?.id,
                        // A second tap on the selected row opens its card.
                        onOpen: (r) =>
                            split && r.id != _selected ? setState(() => _selected = r.id) : unawaited(_open(r)),
                      )
                    : OrderRowsCards(rows: data.items, onOpen: _open),
              ),
            ),
            OrderPager31(
              note: _updated(context),
              total: data.total,
              page: _page,
              size: _size,
              onPage: _setPage,
              onSize: _setSize,
            ),
          ],
        );
        if (problems) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 16,
              children: [
                SizedBox(width: 300, child: list),
                Expanded(
                  child: row == null
                      ? const SizedBox.shrink()
                      : OrderSidePanel(
                          key: ValueKey(row.id),
                          row: row,
                          banner: true,
                          actions: _actions,
                          onOpen: (tab) => unawaited(_open(row, tab)),
                          onChanged: () => _load(reload: true),
                        ),
                ),
                SizedBox(
                  width: 300,
                  child: row == null
                      ? const SizedBox.shrink()
                      : OrderProblemAside(key: ValueKey('aside-${row.id}'), row: row, api: widget.api, actions: _actions),
                ),
              ],
            ),
          );
        }
        if (row == null) return wide ? Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: list) : list;
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              Expanded(child: list),
              SizedBox(
                width: 360,
                child: OrderSidePanel(
                  row: row,
                  actions: _actions,
                  onOpen: (tab) => unawaited(_open(row, tab)),
                  onChanged: () => _load(reload: true),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget? _updated(BuildContext context) {
    final at = _updatedAt;
    if (at == null || !ShellTitle.above(context)) return null;
    String two(int v) => v.toString().padLeft(2, '0');
    return Text(
      WireStrings.of(context).count('ordUpdated', '${two(at.hour)}:${two(at.minute)}'),
      key: const Key('orders-updated'),
      style: ZV31Text.caption.copyWith(color: ZV31.of(context).inkMuted),
    );
  }

  Widget _searchField(WireStrings w, {bool filtersButton = true}) => Builder(
    builder: (context) => OrderSearch31(
      controller: _search,
      hint: w['ordSearchHint'],
      maxLength: 120,
      onChanged: _onSearch,
      suffix: filtersButton && MediaQuery.sizeOf(context).width < 880
          ? IconButton(
              key: const Key('orders-filters-toggle'),
              tooltip: Strings.of(context)['ordFilterStatus'],
              onPressed: () => setState(() => _filtersOpen = !_filtersOpen),
              icon: ZV31Icon(ZV31Glyph.filter, size: 22, color: ZV31.of(context).primary),
            )
          : null,
    ),
  );

  List<Widget> _phoneHead(BuildContext context, Strings s, WireStrings w) => [
    if (!ShellTitle.above(context)) OrdersHeader(onRefresh: () => _load(reload: true), updatedAt: _updatedAt),
    ProblemPhoneBar(
      filters: _filters,
      onChanged: (next) {
        if (next.query.isEmpty) {
          _debounce?.cancel();
          _search.clear();
        }
        _apply(next);
      },
      total: _data?.total,
      cities: _cities,
      services: _services,
      searchOpen: _searchOpen,
      onSearch: () {
        setState(() => _searchOpen = !_searchOpen);
        // A closed field must not keep filtering the queue unseen.
        if (!_searchOpen && _search.text.isNotEmpty) {
          _debounce?.cancel();
          _search.clear();
          _apply(_filters.copyWith(query: ''));
        }
      },
      mapView: _mapView,
      onView: (map) => setState(() => _mapView = map),
    ),
    if (_searchOpen && !_mapView)
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: _searchField(w, filtersButton: false),
      ),
    if (_opening) const LinearProgressIndicator(minHeight: 2),
  ];

  /// Header, search, tabs and (when opened) counters and filters. The map view has its own filter panel.
  List<Widget> _head(BuildContext context, Strings s, WireStrings w, double width) {
    final wide = width >= 880;
    final shellTitle = ShellTitle.above(context);
    final chips = OrdersServerFilterBar(filters: _filters, onChanged: _apply, cities: _cities, services: _services);
    return [
      if (!shellTitle) OrdersHeader(onRefresh: () => _load(reload: true), updatedAt: _updatedAt),
      OrdersToolbar(
        search: _mapView ? null : _searchField(w),
        mapView: _mapView,
        onView: (map) => setState(() => _mapView = map),
        filtersOpen: _filtersOpen,
        onFilters: () => setState(() => _filtersOpen = !_filtersOpen),
        filtered:
            _filters.city != null || _filters.offerId != null || _filters.range != null || _filters.status != null,
        // The narrow toolbar keeps the filter button inside the search field.
        toggleInSearch: true,
        chips: wide && !_mapView ? chips : null,
        trailing: [
          if (shellTitle)
            IconButton(
              key: const Key('orders-refresh'),
              tooltip: s['ordRefresh'],
              onPressed: () => _load(reload: true),
              icon: const Icon(Icons.refresh),
            ),
        ],
      ),
      if (!_mapView) ...[
        if (!widget.problemsOnly) Padding(
          padding: EdgeInsets.fromLTRB(wide ? 24 : 16, 0, wide ? 24 : 16, 4),
          child: OrdersMonitorTabs(
            data: _data,
            selected: _selectedSegment,
            filtered: _filters.active,
            onSelect: _segment,
          ),
        ),
        if (_filtersOpen)
          V2MorePanel(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.sm),
                child: OrdersMonitorTiles(data: _data, filtered: _filters.active),
              ),
              if (!wide) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: chips),
            ],
          ),
      ],
      if (_opening) const LinearProgressIndicator(minHeight: 2),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return RealtimeRefresh(
      topics: LiveTopics.orders,
      onRefresh: _refreshLive,
      child: OrderV31Theme(builder: (context) => _screen(context, Strings.of(context), WireStrings.of(context))),
    );
  }

  Widget _screen(BuildContext context, Strings s, WireStrings w) {
    return Scaffold(
      backgroundColor: ZV31.of(context).surface,
      body: LayoutBuilder(
        builder: (context, bounds) {
          // Short or large-text screens: the head scrolls away with the list instead of squeezing it.
          if (_phoneQueue(context)) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ..._phoneHead(context, s, w),
                Expanded(child: _body(s, w)),
              ],
            );
          }
          final scrollAll = !_mapView && (bounds.maxHeight < 800 || MediaQuery.textScalerOf(context).scale(16) > 22);
          if (scrollAll) {
            return NestedScrollView(
              headerSliverBuilder: (context, _) => [
                SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: _head(context, s, w, bounds.maxWidth),
                  ),
                ),
              ],
              body: _body(s, w),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ..._head(context, s, w, bounds.maxWidth),
              Expanded(child: _body(s, w)),
            ],
          );
        },
      ),
    );
  }
}
