import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'biz_states.dart';
import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'order_navigation.dart';
import 'order_presentation.dart' show eventActionLabel;
import 'queue_filter_pill.dart';
import 'v31_work_theme.dart';
import 'strings.dart';
import '../realtime/live_reload.dart';

enum _NtfFilter { all, orders, company, system }

/// Business notifications (V3.1, BZ-V3-025): back bar, filter chips (Все / Заказы / Компания / Система),
/// day sections (Сегодня/Вчера/дата) and one row per event; an accent dot marks the unread ones.
/// The partner feed carries only booking events, so Компания/Система are honest empty tabs
/// (no such source exists server-side). Order numbers come with the feed.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, required this.api, this.openBookingId});

  /// Set when the screen is opened from a tapped push: the order it names is opened once the feed is shown.
  final String? openBookingId;
  final OrdersApi api;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> with LiveReload<NotificationsScreen> {
  Feed? _feed;
  bool _failed = false;
  bool _readAllLocal = false;
  final _fresh = <Object>{};
  _NtfFilter _filter = _NtfFilter.all;

  @override
  Set<String> get liveTopics => const {RealtimeTopics.notification, RealtimeTopics.order, RealtimeTopics.chat, RealtimeTopics.payment, RealtimeTopics.review};

  /// New items are marked read only while the person is looking; dots of this visit stay.
  @override
  Future<void> liveReload() async {
    final feed = await widget.api.notifications();
    if (!mounted) return;
    setState(() {
      _fresh.addAll([for (final n in _feed?.items ?? const <FeedItem>[]) if (!n.read) n.id]);
      if (feed.unread > 0) _readAllLocal = false;
      _feed = feed;
      _failed = false;
    });
    if (feed.unread > 0 && (ModalRoute.of(context)?.isCurrent ?? false)) await widget.api.markNotificationsRead();
  }

  @override
  void initState() {
    super.initState();
    _load();
    final id = widget.openBookingId;
    if (id != null) WidgetsBinding.instance.addPostFrameCallback((_) => _openBooking(id));
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final f = await widget.api.notifications();
      if (!mounted) return;
      setState(() => _feed = f);
      if (f.unread > 0) {
        try {
          await widget.api.markNotificationsRead();
        } catch (_) {
          // the badge simply stays until the next visit
        }
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _markAll() async {
    try {
      await widget.api.markNotificationsRead();
    } catch (_) {
      // dots stay; the next visit retries server-side
      return;
    }
    if (!mounted) return;
    setState(() => _readAllLocal = true);
  }

  bool _isUnread(FeedItem n) => (!n.read || _fresh.contains(n.id)) && !_readAllLocal;

  Future<void> _open(FeedItem item) => _openBooking(item.bookingId);

  Future<void> _openBooking(String? bookingId) async {
    final s = Strings.of(context);
    Order? order;
    try {
      for (final o in await widget.api.list()) {
        if (o.id == bookingId) order = o;
      }
    } catch (_) {
      order = null;
    }
    if (!mounted) return;
    final found = order;
    if (found == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['actionFailed'])));
      return;
    }
    await openBusinessOrder(
      context,
      api: widget.api,
      order: found,
    );
    if (mounted) await _load();
  }

  String _title(Strings s, FeedItem n) => switch (n.action) {
        'create' => s['newOrderTitle'],
        'confirm' => s['ntfTitleNeedsSpecialist'],
        'complete' => s['ntfTitleCompleted'],
        'completion_confirmed' => s['ntfSubClientConfirmed'],
        // The shared feed helper does not know the payment events yet.
        _ when n.action.startsWith('payment_') => eventActionLabel(s, n.action),
        _ => describeFeedItem(n, (k) => s[k]),
      };

  String _subtitle(FeedItem n) {
    String p2(int v) => v.toString().padLeft(2, '0');
    return [if (n.orderNumber != null) '№${n.orderNumber}', n.serviceTitle, '${p2(n.at.hour)}:${p2(n.at.minute)}'].join(' · ');
  }

  IconData _icon(FeedItem n) => switch (n.action) {
        _ when n.action.startsWith('payment_') => Icons.credit_card_outlined,
        _ when n.action.startsWith('dispute_') => Icons.shield_outlined,
        'create' => Icons.inbox_outlined,
        'confirm' || 'assign' => Icons.person_outline,
        'complete' || 'completion_confirmed' || 'accept' => Icons.check_circle_outline,
        'review' => Icons.star_outline,
        _ => Icons.notifications_none,
      };

  Widget _row(Strings s, ZV31 z, FeedItem n) => ZV31ListRow(
        key: Key('notification-${n.id}'),
        title: _title(s, n),
        subtitle: _subtitle(n),
        leading: Stack(clipBehavior: Clip.none, children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusThumb)),
            child: Icon(_icon(n), size: 20, color: z.ink),
          ),
          if (_isUnread(n))
            Positioned(
              top: -2,
              right: -2,
              child: Container(
                key: Key('notification-unread-${n.id}'),
                width: 10,
                height: 10,
                decoration: BoxDecoration(shape: BoxShape.circle, color: z.accent, border: Border.all(color: z.bg, width: 2)),
              ),
            ),
        ]),
        onTap: () => _open(n),
      );

  Widget _filtersBar(Strings s) {
    Widget chip(_NtfFilter filter, String label, String key) => QueueFilterPill(
          key: Key(key),
          label: label,
          count: null,
          selected: _filter == filter,
          onTap: () => setState(() => _filter = filter),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, ZSpace.xs, 20, 0),
      child: Wrap(spacing: ZSpace.sm, runSpacing: ZSpace.sm, children: [
        chip(_NtfFilter.all, s['disputeAll'], 'ntf-filter-all'),
        chip(_NtfFilter.orders, s['ntfFilterOrders'], 'ntf-filter-orders'),
        chip(_NtfFilter.company, s['ntfFilterCompany'], 'ntf-filter-company'),
        chip(_NtfFilter.system, s['ntfFilterSystem'], 'ntf-filter-system'),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => V31WorkTheme(child: Builder(builder: _content));

  Widget _content(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final feed = _feed;
    final filtered = switch (_filter) {
      _NtfFilter.all || _NtfFilter.orders => feed?.items ?? const <FeedItem>[],
      _NtfFilter.company || _NtfFilter.system => const <FeedItem>[],
    };
    // Day sections in feed order (newest first from the server).
    final sections = <(String, List<FeedItem>)>[];
    for (final item in filtered) {
      final now = CityTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final day = DateTime(item.at.year, item.at.month, item.at.day);
      final label = day == today
          ? s['todayWord']
          : day == today.subtract(const Duration(days: 1))
              ? s['yesterdayWord']
              : formatDay(s.lang, item.at);
      if (sections.isEmpty || sections.last.$1 != label) {
        sections.add((label, [item]));
      } else {
        sections.last.$2.add(item);
      }
    }
    return Scaffold(
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ZV31AppBar.back(title: s['notificationsTitle'], backLabel: s['back'], onBack: () => Navigator.of(context).maybePop()),
        _filtersBar(s),
        Expanded(child: _list(s, z, feed, filtered, sections)),
      ]),
    );
  }

  Widget _section(Strings s, ZV31 z, String label, {required bool first}) => Padding(
        padding: const EdgeInsets.only(top: ZSpace.sm),
        child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: ZSpace.sm, children: [
          Semantics(header: true, child: Text(label, key: Key('ntf-section-$label'), style: ZV31Text.section.copyWith(color: z.ink))),
          if (first) TextButton(key: const Key('notifications-mark-all'), onPressed: _markAll, child: Text(s['ntfMarkAllRead'])),
        ]),
      );

  Widget _list(Strings s, ZV31 z, Feed? feed, List<FeedItem> filtered, List<(String, List<FeedItem>)> sections) => _failed
          ? BizErrorState(key: const Key('notifications-failed'), title: s['notificationsFailed'], message: s['loadFailedBody'], retryLabel: s['retry'], onRetry: _load)
          : feed == null
              ? ListView(padding: const EdgeInsets.all(ZSpace.md), children: [for (var i = 0; i < 4; i++) const Padding(padding: EdgeInsets.only(bottom: 10), child: ZSkeleton(height: 72))])
              : filtered.isEmpty
                  ? BizEmptyState(key: const Key('notifications-empty'), title: s['notificationsEmptyTitle'], message: s['notificationsEmptyBody'])
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView(
                        key: const Key('notifications'),
                        padding: const EdgeInsets.fromLTRB(20, ZSpace.xs, 20, ZSpace.xl),
                        children: [
                          for (final (index, (label, items)) in sections.indexed) ...[
                            _section(s, z, label, first: index == 0),
                            for (final n in items) _row(s, z, n),
                          ],
                        ],
                      ),
                    );
}
