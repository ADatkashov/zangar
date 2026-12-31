import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../shell/support_screen.dart';
import '../ui/strings.dart';
import '../verticals/vertical_module.dart';
import '../verticals/verticals_api.dart' show Vertical;
import 'order_history_screen.dart';
import 'orders_controller.dart';
import 'orders_models.dart';
import 'orders_widgets.dart';
import 'review_screen.dart';
import 'unified_orders.dart';
import 'scope.dart';

/// Screen №8 "Мои заказы": the bottom-navigation tab. State lives in [OrdersController], so the selected tab, the loaded pages
/// and the search text are still there when the user comes back from an order.
class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key, required this.active, this.onChoose});
  final bool active;

  /// "Выбрать услугу" on an empty "Активные" tab (opens the catalog).
  final VoidCallback? onChoose;

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  final _scroll = ScrollController();
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  Timer? _debounce;
  bool _searching = false;
  OrdersController? _c;

  /// Direction shown in the list; null is every direction.
  String? _filter;
  String _lang = '';

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final c = OrdersScope.of(context).controller;
    final lang = Strings.of(context).lang;
    final langChanged = _lang.isNotEmpty && lang != _lang;
    _lang = lang;
    c.lang = lang;
    VerticalScope.of(context); // rebuild when another direction's visits arrive
    if (!identical(c, _c)) {
      _c = c;
      _search.text = c.query;
      _searching = c.query.isNotEmpty;
    }
    if (widget.active) _enter(c, refresh: langChanged);
  }

  @override
  void didUpdateWidget(OrdersScreen old) {
    super.didUpdateWidget(old);
    final c = _c;
    if (c == null) return;
    if (widget.active && !old.active) _enter(c, refresh: true);
    if (!widget.active && old.active) c.stopPolling();
  }

  bool _entered = false;

  void _enter(OrdersController c, {required bool refresh}) {
    if (!_entered) {
      _entered = true;
      c.startPolling();
      unawaited(c.load());
      _refreshVerticals();
    } else if (refresh) {
      unawaited(c.refresh());
      _refreshVerticals();
    }
  }

  void _refreshVerticals() {
    // After the frame: a module notifies as soon as it starts loading.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(VerticalScope.read(context).refresh(_lang, signedIn: true));
    });
  }

  Future<void> _refreshAll() async {
    await Future.wait([_c!.refresh(), VerticalScope.read(context).refresh(_lang, signedIn: true)]);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _c?.stopPolling();
    _scroll.dispose();
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scroll.hasClients && _scroll.position.extentAfter < 600) unawaited(_c?.loadMore());
  }

  void _onSearch(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => _c?.setQuery(text));
  }

  void _toggleSearch() {
    setState(() => _searching = !_searching);
    if (_searching) {
      _searchFocus.requestFocus();
    } else {
      _debounce?.cancel();
      _search.clear();
      _c?.setQuery('');
      FocusManager.instance.primaryFocus?.unfocus();
    }
  }

  Future<void> _open(OrderCardData o) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => OrderHistoryScreen(orderId: o.id)));
    if (mounted) unawaited(_c?.refresh());
  }

  Future<void> _rate(OrderCardData o) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ReviewScreen(orderId: o.id)));
    if (mounted) unawaited(_c?.refresh());
  }

  void _help() => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SupportScreen()));

  @override
  Widget build(BuildContext context) {
    final c = OrdersScope.of(context).controller;
    final colors = ZHomeColors.of(context);
    return RealtimeRefresh(topics: const {RealtimeTopics.order, RealtimeTopics.payment, RealtimeTopics.review}, onRefresh: () async {
      if (_entered) {
        _refreshVerticals();
        await _c?.sync();
      }
    }, child: ColoredBox(
      color: colors.page,
      child: LayoutBuilder(builder: (context, box) {
        return ZHomeScale(
          unit: ZHomeScale.unitFor(box.maxWidth, density: 0.9),
          child: Builder(builder: (context) {
            final u = context.hpx;
            final s = Strings.of(context);
            return ListenableBuilder(
              listenable: c,
              builder: (context, _) => Column(children: [
                _Header(searching: _searching, controller: _search, focus: _searchFocus, onToggle: _toggleSearch, onChanged: _onSearch),
                SizedBox(height: u(10)),
                OrdersTabs(current: c.tab, counts: _counts(c, VerticalScope.of(context)), onSelected: c.selectTab),
                SizedBox(height: u(24)),
                if (!VerticalScope.of(context).isEmpty) OrdersFilter(registry: VerticalScope.of(context), selected: _filter, onSelected: (f) => setState(() => _filter = f)),
                Expanded(child: _body(context, c, s)),
              ]),
            );
          }),
        );
      }),
    ));
  }

  OrderCounts _counts(OrdersController c, VerticalRegistry registry) {
    // Other directions count the visits they have loaded.
    int of(OrdersTab tab) => verticalOrders(context, registry, tab, null).length;
    return OrderCounts(c.counts.active + registry.modules.fold(0, (n, m) => n + m.activeOrders),
        c.counts.completed + of(OrdersTab.completed), c.counts.cancelled + of(OrdersTab.cancelled));
  }

  Widget _body(BuildContext context, OrdersController c, Strings s) {
    final u = context.hpx;
    final colors = ZHomeColors.of(context);
    final searching = c.query.isNotEmpty;
    Widget scroller(List<Widget> children) => RefreshIndicator(
          onRefresh: _refreshAll,
          child: ListView(controller: _scroll, physics: const AlwaysScrollableScrollPhysics(), keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, children: children),
        );

    final registry = VerticalScope.of(context);
    // Server search covers home services only, so other directions step aside while a search is typed.
    final extra = searching ? const <VerticalOrder>[] : verticalOrders(context, registry, c.tab, _filter);
    final home = _filter == null || _filter == Vertical.homeServices ? c.items : const <OrderCardData>[];
    final homeWanted = _filter == null || _filter == Vertical.homeServices;

    if (extra.isEmpty && (homeWanted ? c.phase == ListPhase.loading && c.items.isEmpty || c.phase == ListPhase.idle : verticalLoading(registry, _filter))) {
      return Semantics(
        label: s['rvSending'],
        child: ListView(key: const Key('orders-skeleton'), physics: const NeverScrollableScrollPhysics(), children: const [OrderSkeleton(), OrderSkeleton()]),
      );
    }
    final homeFailed = homeWanted && c.phase == ListPhase.failed && c.items.isEmpty;
    final otherFailed = verticalFailed(registry, _filter);
    if (extra.isEmpty && (homeFailed || otherFailed && !homeWanted)) {
      return scroller([
        SizedBox(height: u(120)),
        _Message(key: const Key('orders-error'), icon: Icons.cloud_off_rounded, title: s['orLoadFailed'], body: s['orLoadFailedSub'], action: s['retry'], onAction: _refreshAll),
      ]);
    }
    if (extra.isEmpty && home.isEmpty) {
      final (title, body) = searching
          ? (s['orEmptySearch'], s['orEmptySearchSub'])
          : switch (c.tab) {
              OrdersTab.active => (s['orEmptyActive'], s['orEmptyActiveSub']),
              OrdersTab.completed => (s['orEmptyDone'], s['orEmptyDoneSub']),
              OrdersTab.cancelled => (s['orEmptyCancelled'], s['orEmptyCancelledSub']),
            };
      return scroller([
        SizedBox(height: u(120)),
        _Message(
          key: const Key('orders-empty'),
          icon: searching ? Icons.search_off_rounded : Icons.receipt_long_outlined,
          title: title,
          body: body,
          action: !searching && c.tab == OrdersTab.active && widget.onChoose != null ? s['orChoose'] : null,
          onAction: widget.onChoose,
        ),
        ...verticalMore(registry, _filter, s['orLoadMore']),
        HelpCard(onTap: _help),
      ]);
    }
    return scroller([
      if (homeFailed || otherFailed)
        TextButton.icon(key: const Key('orders-partial-retry'), onPressed: _refreshAll, icon: const Icon(Icons.refresh_rounded), label: Text(s['orLoadFailed'])),
      ...mergeOrders(c.tab, [for (final o in home) VerticalOrder(at: o.slot, card: OrderCardView(order: o, onOpen: () => _open(o), onRate: () => _rate(o)))], extra),
      if (!homeWanted) const SizedBox.shrink()
      else if (c.loadingMore) Padding(padding: EdgeInsets.all(u(30)), child: const Center(child: CircularProgressIndicator())),
      if (c.moreFailed)
        Padding(
          padding: EdgeInsets.symmetric(horizontal: u(40), vertical: u(10)),
          child: Column(children: [
            Text(s['orMoreFailed'], style: zHomeText(size: u(26), color: colors.hint)),
            TextButton(key: const Key('orders-more-retry'), onPressed: c.loadMore, child: Text(s['retry'])),
          ]),
        )
      else if (c.hasMore && !c.loadingMore)
        Padding(padding: EdgeInsets.symmetric(vertical: u(10)), child: Center(child: TextButton(key: const Key('orders-more'), onPressed: c.loadMore, child: Text(s['orLoadMore'])))),
      ...verticalMore(registry, _filter, s['orLoadMore']),
      HelpCard(onTap: _help),
    ]);
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.searching, required this.controller, required this.focus, required this.onToggle, required this.onChanged});
  final bool searching;
  final TextEditingController controller;
  final FocusNode focus;
  final VoidCallback onToggle;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(u(45), u(34), u(30), 0),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: u(100)),
        child: searching
            ? Row(children: [
                Expanded(
                  child: TextField(
                    key: const Key('orders-search-field'),
                    controller: controller,
                    focusNode: focus,
                    onChanged: onChanged,
                    textInputAction: TextInputAction.search,
                    style: zHomeText(size: u(32), color: c.ink),
                    decoration: InputDecoration(
                      hintText: s['orSearchHint'],
                      hintStyle: zHomeText(size: u(30), color: c.hint),
                      prefixIcon: Icon(Icons.search_rounded, color: c.hint),
                      filled: true,
                      fillColor: c.field,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(u(40)), borderSide: BorderSide.none),
                      isDense: true,
                    ),
                  ),
                ),
                IconButton(key: const Key('orders-search-close'), tooltip: s['orSearchClose'], onPressed: onToggle, icon: Icon(Icons.close_rounded, color: c.ink)),
              ])
            : Row(children: [
                Expanded(child: Semantics(header: true, child: Text(s['orTitle'], key: const Key('orders-title'), style: zHomeText(size: u(56), weight: FontWeight.w800, color: c.ink, height: 1.15)))),
                IconButton(key: const Key('orders-search'), tooltip: s['orSearch'], onPressed: onToggle, iconSize: u(56), icon: Icon(Icons.search_rounded, color: c.ink)),
              ]),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({super.key, required this.icon, required this.title, required this.body, this.action, this.onAction});
  final IconData icon;
  final String title;
  final String body;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: u(70), vertical: u(30)),
      child: Column(children: [
        Container(width: u(300), height: u(300), decoration: BoxDecoration(color: c.accentSoft, shape: BoxShape.circle), child: Icon(icon, color: c.accent, size: u(150))),
        SizedBox(height: u(44)),
        Text(title, textAlign: TextAlign.center, style: zHomeText(size: u(46), weight: FontWeight.w800, color: c.ink, height: 1.2)),
        SizedBox(height: u(12)),
        Text(body, textAlign: TextAlign.center, style: zHomeText(size: u(30), color: c.hint, height: 1.35)),
        if (action != null) ...[SizedBox(height: u(36)), GradientPill(key: const Key('orders-empty-action'), label: action!, icon: Icons.search_rounded, onPressed: onAction)],
      ]),
    );
  }
}
