import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../shell/control_destination.dart';
import '../orders/orders_api.dart';
import '../orders/orders_page_api.dart';
import '../realtime/live.dart';
import '../shell/control_backends.dart';
import '../shell/overview_stats.dart';
import 'order_detail_screen.dart';
import 'orders_filters.dart';
import 'orders_header.dart';
import 'orders_kpi_strip.dart';
import 'orders_list_views.dart';
import 'orders_map_view.dart';
import 'orders_paged_view.dart';
import 'orders_pager.dart';
import 'orders_segments.dart';
import 'strings.dart';

export 'order_detail_screen.dart' show OrderDetailScreen;
export 'order_presentation.dart' show orderStatusKind, orderStatusLabel;

/// Every order across partners, read from the server. With a paged list client ([pageApi] or `ControlBackends.ordersPage`) search,
/// filters and paging run on the server (`OrdersPagedView`); without one the whole list is loaded and filtered here.
/// Opening an order shows its history and the photos the specialist uploaded.
class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key, required this.api, this.pageApi});
  final ControlOrdersApi api;
  final OrdersPageApi? pageApi;

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  List<ControlOrder>? _items;
  bool _failed = false;
  String _segment = 'all';
  String _query = '';
  bool _mapView = false;
  OrderFilters _filters = const OrderFilters();
  int _page = 0;
  int _pageSize = orderPageSizes.first;
  final _search = TextEditingController();
  bool _resolved = false;
  OrdersPageApi? _pageApi;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_resolved) return;
    _resolved = true;
    _pageApi = widget.pageApi ?? ControlBackends.maybeOf(context)?.ordersPage;
    if (_pageApi == null) _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _failed = false;
      _items = null;
    });
    try {
      final r = await widget.api.list();
      if (mounted) setState(() => _items = r);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _refreshLive() => silently(widget.api.list, (r) {
    if (!mounted) return;
    setState(() {
      _items = r;
      _failed = false;
    });
  });

  void _open(ControlOrder o) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(settings: ControlDestination.orderRoute(o.id), builder: (_) => OrderDetailScreen(order: o, api: widget.api)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pageApi = _pageApi;
    if (pageApi != null) {
      return OrdersPagedView(pageApi: pageApi, api: widget.api, catalog: ControlBackends.maybeOf(context)?.catalog);
    }
    return RealtimeRefresh(topics: LiveTopics.orders, onRefresh: _refreshLive, child: _wholeList(context));
  }

  Widget _wholeList(BuildContext context) {
    final s = Strings.of(context);
    final all = _items;
    final now = CityTime.now();
    final problemIds = all == null
        ? <String>{}
        : problemOrders(all, now).map((o) => o.id).toSet();
    final visible = all == null
        ? const <ControlOrder>[]
        : [
            for (final o in all)
              if (orderInSegment(_segment, o, problemIds) &&
                  orderMatchesQuery(o, _query) &&
                  _filters.matches(o))
                o,
          ];
    final page = _page.clamp(0, orderPageCount(visible.length, _pageSize) - 1);
    // At large text the fixed page footer would eat the list: show the whole filtered list then.
    final largeText = MediaQuery.textScalerOf(context).scale(16) > 20;
    final pageItems = largeText
        ? visible
        : orderPageSlice(visible, page, _pageSize);
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OrdersHeader(onRefresh: _load),
          if (all != null)
            OrdersKpiStrip(orders: all, problemIds: problemIds, now: now),
          SizedBox(
            height: 54,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                horizontal: ZSpace.md,
                vertical: ZSpace.xs,
              ),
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
                  for (final (id, labelKey) in orderSegments)
                    Padding(
                      padding: const EdgeInsets.only(right: ZSpace.xs),
                      child: ChoiceChip(
                        key: Key('seg-$id'),
                        label: Text(
                          '${s[labelKey]} (${all == null ? 0 : orderSegmentCount(id, all, problemIds)})',
                        ),
                        selected: _segment == id,
                        onSelected: (_) => setState(() {
                          _segment = id;
                          _page = 0;
                        }),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              ZSpace.md,
              0,
              ZSpace.md,
              ZSpace.sm,
            ),
            child: TextField(
              key: const Key('orders-search'),
              controller: _search,
              onChanged: (v) => setState(() {
                _query = v;
                _page = 0;
              }),
              decoration: InputDecoration(
                hintText: s['ordersSearchHint'],
                prefixIcon: const Icon(Icons.search),
                isDense: true,
              ),
            ),
          ),
          if (all != null)
            OrdersFilterBar(
              orders: all,
              filters: _filters,
              onChanged: (f) => setState(() {
                _filters = f;
                _page = 0;
              }),
            ),
          Expanded(
            child: _failed
                ? ZStateView(
                    key: const Key('orders-failed'),
                    icon: Icons.cloud_off_outlined,
                    title: s['ordersFailed'],
                    actionLabel: s['retry'],
                    onAction: _load,
                  )
                : all == null
                ? ListView(
                    padding: const EdgeInsets.all(ZSpace.md),
                    children: [
                      for (var i = 0; i < 5; i++)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 10),
                          child: ZSkeleton(height: 84),
                        ),
                    ],
                  )
                : _mapView
                ? OrdersMapView(orders: visible, onOpen: _open)
                : visible.isEmpty
                ? ZStateView(
                    key: const Key('orders-empty'),
                    icon: Icons.inbox_outlined,
                    title: s['ordersEmptyTitle'],
                    message: s['ordersEmptyBody'],
                  )
                : Column(
                    children: [
                      Expanded(
                        child: RefreshIndicator(
                          onRefresh: _load,
                          child: LayoutBuilder(
                            builder: (context, bounds) => bounds.maxWidth >= 960
                                ? OrdersTable(orders: pageItems, onOpen: _open)
                                : OrdersCardList(
                                    orders: pageItems,
                                    onOpen: _open,
                                  ),
                          ),
                        ),
                      ),
                      if (!largeText)
                        OrdersPager(
                          total: visible.length,
                          page: page,
                          size: _pageSize,
                          onPage: (p) => setState(() => _page = p),
                          onSize: (n) => setState(() {
                            _pageSize = n;
                            _page = 0;
                          }),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
