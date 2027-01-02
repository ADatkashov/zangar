import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../ui/strings.dart';
import '../verticals/vertical_module.dart';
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
  Timer? _debounce;
  OrdersController? _c;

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
    super.dispose();
  }

  void _onScroll() {
    if (_scroll.hasClients && _scroll.position.extentAfter < 600) unawaited(_c?.loadMore());
  }

  void _onSearch(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => _c?.setQuery(text));
  }

  void _clearSearch() {
    _debounce?.cancel();
    _search.clear();
    _c?.setQuery('');
    FocusManager.instance.primaryFocus?.unfocus();
  }

  /// The search is drawn on "active" only (127:104109), so another tab must not stay filtered by it.
  void _selectTab(OrdersTab t) {
    _c!.selectTab(t);
    if (t != OrdersTab.active && (_search.text.isNotEmpty || _c!.query.isNotEmpty)) _clearSearch();
  }

  Future<void> _open(OrderCardData o) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => OrderHistoryScreen(orderId: o.id)));
    if (mounted) unawaited(_c?.refresh());
  }

  Future<void> _rate(OrderCardData o) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ReviewScreen(orderId: o.id)));
    if (mounted) unawaited(_c?.refresh());
  }

  @override
  Widget build(BuildContext context) {
    final c = OrdersScope.of(context).controller;
    return RealtimeRefresh(topics: const {RealtimeTopics.order, RealtimeTopics.payment, RealtimeTopics.review}, onRefresh: () async {
      if (_entered) {
        _refreshVerticals();
        await _c?.sync();
      }
    }, child: Material(
      color: ZV31.of(context).bg,
      child: LayoutBuilder(builder: (context, box) {
        return ZHomeScale(
          unit: ZHomeScale.unitFor(box.maxWidth, density: 0.9),
          child: Builder(builder: (context) {
            final s = Strings.of(context);
            return ListenableBuilder(
              listenable: c,
              builder: (context, _) => Column(children: [
                const _Header(),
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
    final z = ZV31.of(context);
    final searching = c.query.isNotEmpty;
    // As on V3.1 only the title stays: the switch and the search scroll away with the cards.
    Widget scroller(List<Widget> children, {bool search = true}) => RefreshIndicator(
          onRefresh: _refreshAll,
          child: ListView(controller: _scroll, physics: const AlwaysScrollableScrollPhysics(), keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, children: [
            OrdersTabs(current: c.tab, counts: _counts(c, VerticalScope.of(context)), onSelected: _selectTab),
            if (search && c.tab == OrdersTab.active) _Search(controller: _search, onChanged: _onSearch, onClear: _clearSearch) else const SizedBox(height: 10),
            ...children,
          ]),
        );

    final registry = VerticalScope.of(context);
    // Server search covers home services only, so other directions step aside while a search is typed.
    final extra = searching ? const <VerticalOrder>[] : verticalOrders(context, registry, c.tab, null);
    final home = c.items;

    if (extra.isEmpty && (c.phase == ListPhase.loading && c.items.isEmpty || c.phase == ListPhase.idle)) {
      return scroller([
        Semantics(label: s['rvSending'], child: const Column(key: Key('orders-skeleton'), children: [OrderSkeleton(), OrderSkeleton()])),
      ]);
    }
    final homeFailed = c.phase == ListPhase.failed && c.items.isEmpty;
    final otherFailed = verticalFailed(registry, null);
    if (extra.isEmpty && homeFailed) {
      return scroller([
        const SizedBox(height: 40),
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
        SizedBox(height: searching ? 40 : 8),
        _Message(
          key: const Key('orders-empty'),
          icon: searching ? Icons.search_off_rounded : null,
          title: title,
          body: body,
          action: !searching && c.tab == OrdersTab.active && widget.onChoose != null ? s['orChoose'] : null,
          onAction: widget.onChoose,
        ),
        ...verticalMore(registry, null, s['orLoadMore']),
      ], search: searching);
    }
    return scroller([
      if (homeFailed || otherFailed)
        TextButton.icon(key: const Key('orders-partial-retry'), onPressed: _refreshAll, icon: const Icon(Icons.refresh_rounded), label: Text(s['orLoadFailed'])),
      ...mergeOrders(c.tab, [for (final o in home) VerticalOrder(at: o.slot, card: OrderCardView(order: o, onOpen: () => _open(o), onRate: () => _rate(o)))], extra),
      if (c.loadingMore) const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator())),
      if (c.moreFailed)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
          child: Column(children: [
            Text(s['orMoreFailed'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
            TextButton(key: const Key('orders-more-retry'), onPressed: c.loadMore, child: Text(s['retry'])),
          ]),
        )
      else if (c.hasMore && !c.loadingMore)
        Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Center(child: TextButton(key: const Key('orders-more'), onPressed: c.loadMore, child: Text(s['orLoadMore'])))),
      ...verticalMore(registry, null, s['orLoadMore']),
    ]);
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Semantics(header: true, child: Text(Strings.of(context)['orTitle'], key: const Key('orders-title'), style: ZV31Text.headline.copyWith(color: z.ink))),
      ),
    );
  }
}

class _Search extends StatelessWidget {
  const _Search({required this.controller, required this.onChanged, required this.onClear});
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final border = OutlineInputBorder(borderRadius: BorderRadius.circular(z.radiusControl), borderSide: BorderSide.none);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
      child: ValueListenableBuilder(
        valueListenable: controller,
        builder: (context, value, _) => TextField(
          key: const Key('orders-search-field'),
          controller: controller,
          onChanged: onChanged,
          textInputAction: TextInputAction.search,
          style: ZV31Text.body.copyWith(color: z.ink),
          decoration: InputDecoration(
            hintText: s['orSearchHint'],
            hintStyle: ZV31Text.body.copyWith(color: z.inkMuted),
            prefixIcon: Icon(Icons.search_rounded, color: z.ink, size: 22),
            suffixIcon: value.text.isEmpty ? null : IconButton(key: const Key('orders-search-close'), tooltip: s['orSearchClose'], onPressed: onClear, icon: Icon(Icons.close_rounded, color: z.ink, size: 22)),
            filled: true,
            fillColor: z.surfaceAlt,
            contentPadding: const EdgeInsets.symmetric(vertical: 17),
            border: border,
            enabledBorder: border,
          ),
        ),
      ),
    );
  }
}

/// `V3/State/Empty` and its error variant. Without an [icon] it draws the illustration of 127:104140.
class _Message extends StatelessWidget {
  const _Message({super.key, required this.icon, required this.title, required this.body, this.action, this.onAction});
  final IconData? icon;
  final String title;
  final String body;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 0, 32, 24),
      child: Column(children: [
        if (icon case final glyph?)
          CircleAvatar(radius: 56, backgroundColor: z.primarySoft, child: Icon(glyph, color: z.onPrimarySoft, size: 48))
        else
          const _EmptyArt(),
        const SizedBox(height: 24),
        Text(title, textAlign: TextAlign.center, style: ZV31Text.section.copyWith(color: z.ink)),
        const SizedBox(height: 8),
        Text(body, textAlign: TextAlign.center, style: ZV31Text.body.copyWith(color: z.inkMuted)),
        if (action != null) ...[const SizedBox(height: 20), FilledButton(key: const Key('orders-empty-action'), onPressed: onAction, child: Text(action!, textAlign: TextAlign.center))],
      ]),
    );
  }
}

class _EmptyArt extends StatelessWidget {
  const _EmptyArt();

  @override
  Widget build(BuildContext context) {
    final soft = ZV31.of(context).primarySoft;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: 188,
        child: Stack(alignment: Alignment.center, children: [
          DecoratedBox(decoration: BoxDecoration(color: soft.withValues(alpha: .55), shape: BoxShape.circle), child: const SizedBox.square(dimension: 188)),
          DecoratedBox(decoration: BoxDecoration(color: soft, shape: BoxShape.circle), child: const SizedBox.square(dimension: 128)),
          Image.asset('assets/orders/empty.png', key: const Key('orders-empty-art'), width: 168, height: 168),
        ]),
      ),
    );
  }
}
