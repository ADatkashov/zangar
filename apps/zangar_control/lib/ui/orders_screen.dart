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
import 'order_v31.dart';
import 'orders_pager.dart';
import 'orders_pager_v31.dart';
import 'orders_segments.dart';
import 'orders_toolbar.dart';
import 'v2_list.dart';
import 'strings.dart';

export 'order_detail_screen.dart' show OrderDetailScreen;
export 'order_presentation.dart' show orderStatusKind, orderStatusLabel;

/// Every order across partners, read from the server. With a paged list client ([pageApi] or `ControlBackends.ordersPage`) search,
/// filters and paging run on the server (`OrdersPagedView`); without one the whole list is loaded and filtered here.
/// Opening an order shows its history and the photos the specialist uploaded.
class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key, required this.api, this.pageApi, this.problemsOnly = false});
  final ControlOrdersApi api;
  final OrdersPageApi? pageApi;

  /// The problem orders queue: only orders the server (or the list itself) marks as problems, without status tabs.
  final bool problemsOnly;

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  List<ControlOrder>? _items;
  bool _failed = false;
  late String _segment = widget.problemsOnly ? 'problems' : 'all';
  String _query = '';
  bool _mapView = false;
  bool _filtersOpen = false;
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
      MaterialPageRoute<void>(
        settings: ControlDestination.orderRoute(o.id),
        builder: (_) => OrderDetailScreen(order: o, api: widget.api),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pageApi = _pageApi;
    if (pageApi != null) {
      return OrdersPagedView(
        pageApi: pageApi,
        api: widget.api,
        catalog: ControlBackends.maybeOf(context)?.catalog,
        problemsOnly: widget.problemsOnly,
      );
    }
    return RealtimeRefresh(topics: LiveTopics.orders, onRefresh: _refreshLive, child: _wholeList(context));
  }

  Widget _wholeList(BuildContext context) {
    final s = Strings.of(context);
    final all = _items;
    final now = CityTime.now();
    final problemIds = all == null ? <String>{} : problemOrders(all, now).map((o) => o.id).toSet();
    final visible = all == null
        ? const <ControlOrder>[]
        : [
            for (final o in all)
              if (orderInSegment(_segment, o, problemIds) && orderMatchesQuery(o, _query) && _filters.matches(o)) o,
          ];
    final page = _page.clamp(0, orderPageCount(visible.length, _pageSize) - 1);
    // At large text the fixed page footer would eat the list: show the whole filtered list then.
    final largeText = MediaQuery.textScalerOf(context).scale(16) > 20;
    final pageItems = largeText ? visible : orderPageSlice(visible, page, _pageSize);
    return OrderV31Theme(
      builder: (context) => Scaffold(
        backgroundColor: ZV31.of(context).surface,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            OrdersHeader(onRefresh: _load),
            OrdersToolbar(
              search: _mapView
                  ? null
                  : TextField(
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
              mapView: _mapView,
              onView: (map) => setState(() => _mapView = map),
              filtersOpen: _filtersOpen,
              onFilters: () => setState(() => _filtersOpen = !_filtersOpen),
              filtered: _filters.city != null || _filters.service != null || _filters.status != null,
            ),
            if (!widget.problemsOnly) Padding(
              padding: const EdgeInsets.symmetric(horizontal: ZSpace.md),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  spacing: 8,
                  children: [
                    for (final (id, labelKey) in orderSegments)
                      OrderChip31(
                        key: Key('seg-$id'),
                        label: s[labelKey],
                        count: all == null ? null : orderSegmentCount(id, all, problemIds),
                        selected: id == _segment,
                        onTap: () => setState(() {
                          _segment = id;
                          _page = 0;
                        }),
                      ),
                  ],
                ),
              ),
            ),
            if (_filtersOpen && all != null)
              V2MorePanel(
                children: [
                  OrdersKpiStrip(orders: all, problemIds: problemIds, now: now),
                  OrdersFilterBar(
                    orders: all,
                    filters: _filters,
                    onChanged: (f) => setState(() {
                      _filters = f;
                      _page = 0;
                    }),
                  ),
                ],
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
                          const Padding(padding: EdgeInsets.only(bottom: 10), child: ZSkeleton(height: 84)),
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
                              builder: (context, bounds) => bounds.maxWidth >= 880
                                  ? OrdersTable(orders: pageItems, onOpen: _open)
                                  : OrdersCardList(orders: pageItems, onOpen: _open),
                            ),
                          ),
                        ),
                        if (!largeText)
                          OrderPager31(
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
      ),
    );
  }
}
