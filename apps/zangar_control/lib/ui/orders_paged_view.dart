import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../shell/control_destination.dart';
import '../catalog/catalog_api.dart';
import '../orders/orders_api.dart';
import '../orders/orders_page_api.dart';
import 'localization/wire_strings.dart';
import 'order_detail_screen.dart';
import 'orders_header.dart';
import 'kpi_tiles.dart';
import 'orders_list_views.dart';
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
      final f = _filters;
      final result = await widget.pageApi.page(
        status: f.status,
        city: f.city,
        offerId: f.offerId,
        from: f.from,
        to: f.to,
        problem: f.problem ? true : null,
        query: f.query,
        page: _page + 1,
        size: _size,
      );
      if (!mounted || generation != _generation) return;
      final pages = orderPageCount(result.total, _size);
      if (_page >= pages) {
        _page = pages - 1;
        await _load();
        return;
      }
      setState(() => _data = result);
    } on Object catch (e) {
      if (mounted && generation == _generation) setState(() => _error = e);
    }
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

  /// Segment shortcuts over the same query parameters: all, completed (status) and problems (flag).
  void _segment(String id) => _apply(switch (id) {
    'completed' => _filters.copyWith(status: 'completed', problem: false),
    'problems' => _filters.copyWith(problem: true),
    _ => _filters.copyWith(status: null, problem: false),
  });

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
      MaterialPageRoute<void>(settings: ControlDestination.orderRoute((full ?? row.toOrder()).id), builder: (_) => OrderDetailScreen(order: full ?? row.toOrder(), api: widget.api)),
    );
  }

  Widget _segments(Strings s, WireStrings w) {
    final f = _filters;
    final selected = f.problem ? 'problems' : (f.status == 'completed' ? 'completed' : (f.status == null ? 'all' : ''));
    final data = _data;
    String label(String id, String text) => switch (id) {
      'problems' => data == null ? text : '$text (${data.problems})',
      'all' when selected == 'all' && data != null && !f.active => '$text (${data.total})',
      _ => text,
    };
    return SizedBox(
      height: 54,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.xs),
        child: Row(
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
            const SizedBox(width: ZSpace.xs),
            for (final (id, text) in [('all', s['ordSegAll']), ('completed', s['ordSegCompleted']), ('problems', s['ordSegProblems'])])
              Padding(
                padding: const EdgeInsets.only(right: ZSpace.xs),
                child: ChoiceChip(
                  key: Key('seg-$id'),
                  label: Text(label(id, text)),
                  selected: selected == id,
                  onSelected: (_) => _segment(id),
                ),
              ),
          ],
        ),
      ),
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
          final ids = {for (final r in data.items) r.id};
          return OrdersMapView(orders: [for (final o in snap.requireData) if (ids.contains(o.id)) o], onOpen: (o) => Navigator.of(context).push(MaterialPageRoute<void>(settings: ControlDestination.orderRoute(o.id), builder: (_) => OrderDetailScreen(order: o, api: widget.api))));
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

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final w = WireStrings.of(context);
    final data = _data;
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OrdersHeader(onRefresh: () => _load(reload: true)),
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, 0),
            child: KpiGrid(
              tiles: [
                KpiTile(
                  key: const Key('kpi-total'),
                  label: _filters.active ? w['ordKpiFiltered'] : w['ordKpiTotal'],
                  value: '${data?.total ?? 0}',
                  icon: Icons.shopping_bag_outlined,
                  tint: ZangarColors.of(context).primary,
                ),
                KpiTile(
                  key: const Key('kpi-problems'),
                  label: s['ordSegProblems'],
                  value: '${data?.problems ?? 0}',
                  icon: Icons.warning_amber_outlined,
                  tint: ZangarColors.of(context).danger,
                ),
              ],
            ),
          ),
          _segments(s, w),
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.sm),
            child: TextField(
              key: const Key('orders-search'),
              controller: _search,
              maxLength: 120,
              onChanged: _onSearch,
              decoration: InputDecoration(
                hintText: w['ordSearchHint'],
                prefixIcon: const Icon(Icons.search),
                isDense: true,
                counterText: '',
              ),
            ),
          ),
          OrdersServerFilterBar(filters: _filters, onChanged: _apply, cities: _cities, services: _services),
          if (_opening) const LinearProgressIndicator(minHeight: 2),
          Expanded(child: _body(s, w)),
        ],
      ),
    );
  }
}
