import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'biz_states.dart';
import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'order_filters.dart';
import 'order_navigation.dart';
import 'notifications_screen.dart';
import 'queue_filter_pill.dart';
import 'queue_sections.dart';
import 'strings.dart';
import 'v31_domain_switch.dart';
import 'v31_work_theme.dart';
import '../realtime/live_reload.dart';

export 'order_presentation.dart';

/// The company's request queue, read from the server (tenant resolved server-side). Open orders first, ordered by time.
class QueueScreen extends StatefulWidget {
  const QueueScreen({super.key, required this.api, this.autoRefreshInterval, this.onSignOut});
  final OrdersApi api;

  /// Offered when the account has no company; null hides it.
  final VoidCallback? onSignOut;

  /// Interim instead of push: when set by the app entrypoint, the list silently reloads on
  /// this interval and on app resume. Null (widget-test hosts) means manual refresh only.
  final Duration? autoRefreshInterval;

  @override
  State<QueueScreen> createState() => _QueueScreenState();
}

class _QueueScreenState extends State<QueueScreen> with WidgetsBindingObserver, LiveReload<QueueScreen> {
  Timer? _autoTimer;
  List<Order>? _orders;
  Object? _error;
  bool _loading = true;
  int _unread = 0;

  /// When the shown list was read, and whether the connection was lost since.
  DateTime? _readAt;
  bool _offline = false;
  int _unreadRequest = 0;
  OrderFilter _filter = OrderFilter.all;
  String _query = '';
  final _search = TextEditingController();

  @override
  Set<String> get liveTopics => const {RealtimeTopics.order, RealtimeTopics.membership, RealtimeTopics.notification};

  @override
  Future<void> liveReload() => _silentLoad();

  /// Bumped by every change, so a reload that started earlier cannot undo it.
  int _revision = 0;

  @override
  void dispose() {
    _autoTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _search.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final resumed =
        state == AppLifecycleState.resumed &&
        widget.autoRefreshInterval != null;
    if (resumed) _silentLoad();
  }

  /// Timer/resume reload: keeps the current list on screen; a failure keeps the old data too
  /// (the next tick or a manual pull-to-refresh surfaces the honest error state).
  Future<void> _silentLoad() async {
    if (_orders != null) await _load(silent: true);
  }

  int _filterCount(List<Order> orders, OrderFilter filter) =>
      orders.where((o) => matchesOrderFilter(o, filter)).length;

  bool _matchesQuery(Order order) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return order.orderNumber.toLowerCase().contains(q) ||
        order.serviceTitle.toLowerCase().contains(q) ||
        order.address.toLowerCase().contains(q) ||
        (order.specialistName?.toLowerCase().contains(q) ?? false);
  }

  bool _isToday(Order order) => DateUtils.isSameDay(order.slot, CityTime.now());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final interval = widget.autoRefreshInterval;
    if (interval != null && interval > Duration.zero) {
      _autoTimer = Timer.periodic(interval, (_) => _silentLoad());
    }
    _load();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    final revision = ++_revision;
    unawaited(_loadUnread());
    try {
      final orders = await widget.api.list();
      if (!mounted || silent && revision != _revision) return;
      setState(() {
        _orders = orders;
        _loading = false;
        _readAt = CityTime.now();
        _offline = false;
      });
    } catch (e) {
      if (!mounted || silent && revision != _revision) return;
      final offline = _orders != null && isOfflineError(e);
      // silent reload failure: keep showing the current list, and say when it was read if the connection is gone
      if (silent) {
        if (offline) setState(() => _offline = true);
        return;
      }
      setState(() {
        _error = e;
        _loading = false;
        _offline = offline;
      });
    }
  }

  /// The bell dot is optional: a failed count leaves it as it was.
  Future<void> _loadUnread() async {
    final request = ++_unreadRequest;
    try {
      final unread = (await widget.api.notifications()).unread;
      // A slower, older answer must not bring back a dot that was already cleared.
      if (mounted && request == _unreadRequest) setState(() => _unread = unread);
    } catch (_) {}
  }

  Future<void> _open(Order o) async {
    // Pending requests open the dedicated incoming-order decision screen (ref 17);
    // everything else opens the order detail as before.
    await openBusinessOrder(
      context,
      api: widget.api,
      order: o,
    );
    if (mounted) _load(); // the list always reflects the server
  }

  Future<void> _openNotifications() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => NotificationsScreen(api: widget.api)));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) => V31WorkTheme(child: Builder(builder: _content));

  Widget _content(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, ZSpace.md, ZSpace.xs, ZSpace.sm),
              child: Row(children: [
                Expanded(child: Semantics(header: true, child: Text(s['queue'], style: ZV31Text.headline.copyWith(color: ZV31.of(context).ink)))),
                ZV31IconButton(key: const Key('orders-notifications'), glyph: ZV31Glyph.bell, label: s['notificationsTitle'], badge: _unread > 0, onPressed: _openNotifications),
              ]),
            ),
          ),
          const V31DomainSwitch(padding: EdgeInsets.fromLTRB(20, 0, 20, ZSpace.sm)),
          Expanded(child: _body(s, ZV31.of(context))),
        ],
      ),
    );
  }

  Widget _filters(Strings s, ZV31 z) {
    final orders = _orders!;
    final labels = {
      OrderFilter.all: s['orderTabAll'],
      OrderFilter.newOrders: s['orderTabNew'],
      OrderFilter.waiting: s['orderTabWaiting'],
      OrderFilter.inWork: s['orderTabInWork'],
      OrderFilter.completed: s['orderTabCompleted'],
      OrderFilter.cancelled: s['orderTabCancelled'],
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const Key('orders-search'),
          controller: _search,
          onChanged: (value) => setState(() => _query = value),
          decoration: InputDecoration(
            hintText: s['ordersSearchHint'],
            prefixIcon: const Padding(padding: EdgeInsets.all(14), child: ZV31Icon(ZV31Glyph.search, size: 20)),
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    key: const Key('orders-search-clear'),
                    tooltip: s['ordersSearchClear'],
                    icon: Icon(Icons.close, color: z.inkMuted),
                    onPressed: () => setState(() {
                      _search.clear();
                      _query = '';
                    }),
                  ),
            filled: true,
            fillColor: z.surfaceAlt,
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
          ),
        ),
        const SizedBox(height: ZSpace.sm),
        Wrap(
          spacing: ZSpace.sm,
          runSpacing: ZSpace.sm,
          children: [
            for (final MapEntry(key: filter, value: label) in labels.entries)
              QueueFilterPill(
                key: Key('orders-filter-${filter.name}'),
                label: label,
                count: switch (filter) {
                  OrderFilter.completed || OrderFilter.cancelled => null,
                  _ => _filterCount(orders, filter),
                },
                selected: _filter == filter,
                onTap: () => setState(() => _filter = filter),
              ),
          ],
        ),
      ],
    );
  }

  Widget _staleNotice() => _offline && _readAt != null
      ? Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, ZSpace.sm), child: BizStaleBanner(_readAt!))
      : const SizedBox.shrink();

  Widget _body(Strings s, ZV31 z) {
    if (_loading && _orders == null) return const BizLoading();
    final e = _error;
    if (e != null && _orders == null) {
      if (isOfflineError(e)) {
        return BizOfflineState(
          key: const Key('queue-offline'),
          title: s['offlineTitle'],
          message: s['offlineStateBody'],
          retryLabel: s['retry'],
          onRetry: _load,
        );
      }
      if (e is OrdersApiException && e.notPartner) {
        return Column(
          key: const Key('not-linked'),
          children: [
            Expanded(
              child: BizEmptyState(title: s['notLinkedTitle'], message: s['notLinkedBody'], actionLabel: s['refresh'], onAction: _load),
            ),
            if (widget.onSignOut != null)
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: ZSpace.sm),
                  child: ZV31Button(label: s['signOut'], style: ZV31ButtonStyle.text, medium: true, onPressed: widget.onSignOut),
                ),
              ),
          ],
        );
      }
      return BizErrorState(
        key: const Key('queue-error'),
        title: s['loadFailedTitle'],
        message: s['loadFailedBody'],
        retryLabel: s['retry'],
        onRetry: _load,
      );
    }
    final orders = [..._orders!]
      ..sort((a, b) {
        final ac = a.isOpen ? 0 : 1, bc = b.isOpen ? 0 : 1;
        return ac != bc ? ac - bc : a.slot.compareTo(b.slot);
      });
    if (orders.isEmpty) {
      // The frame has no button: pulling down reloads.
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          children: [
            _staleNotice(),
            BizEmptyState(key: const Key('queue-empty'), title: s['jobsEmptyTitle'], message: s['jobsEmptyBody']),
          ],
        ),
      );
    }
    final visible = orders
        .where((o) => matchesOrderFilter(o, _filter) && _matchesQuery(o))
        .toList();
    // One list for matches and no matches: swapping the tree would drop the search field's focus.
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          _staleNotice(),
          // The filters scroll with the list: they must not take the screen at large text sizes.
          Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, ZSpace.xs), child: _filters(s, z)),
          if (visible.isEmpty)
            BizEmptyState(
              key: const Key('orders-no-results'),
              title: s['ordersNoFilterResults'],
              message: s['ordersNoFilterBody'],
              actionLabel: s['ordersResetFilter'],
              onAction: () => setState(() {
                _filter = OrderFilter.all;
                _query = '';
                _search.clear();
              }),
            )
          else if (_query.trim().isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, ZSpace.xs, 20, 0),
              child: Text(s['ordersFound'].replaceAll('{n}', '${visible.length}'), key: const Key('orders-found'), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
            ),
            // Search results are one plain list; each row carries its own day.
            for (final order in visible)
              QueueRow(order: order, today: _isToday(order), dated: true, onTap: () => _open(order)),
          ] else
            for (final entry in queueEntries(s, visible))
              switch (entry) {
                QueueHeading() => QueueSectionTitle(entry.title),
                QueueItem() => QueueRow(order: entry.order, today: entry.today, onTap: () => _open(entry.order)),
              },
        ],
      ),
    );
  }
}
