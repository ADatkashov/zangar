import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'biz_chrome.dart';
import 'biz_colors.dart';
import 'biz_kit.dart';
import 'order_navigation.dart';
import 'order_presentation.dart' show eventActionLabel;
import 'strings.dart';
import '../realtime/live_reload.dart';

enum _NtfFilter { all, orders, company, system }

/// Business notifications (ref 15): violet header with filter pills
/// (Все / Заказы / Компания / Система), day sections (Сегодня/Вчера/дата),
/// kind-tinted cards with medallion icons, HH:mm times and unread dots.
/// The partner feed carries only booking events, so Компания/Система are
/// honest empty tabs (no such source exists server-side); payment amounts from the
/// mock are likewise absent from the contract. Order numbers come with the feed.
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
      notificationsBuilder: (_) => NotificationsScreen(api: widget.api),
    );
    if (mounted) await _load();
  }

  String _title(Strings s, FeedItem n) => switch (n.action) {
        'create' => _numbered(s['newOrderTitle'], n),
        'confirm' => s['ntfTitleNeedsSpecialist'],
        'complete' || 'completion_confirmed' => _numbered(s['ntfTitleCompleted'], n),
        // The shared feed helper does not know the payment events yet.
        _ when n.action.startsWith('payment_') => _numbered(eventActionLabel(s, n.action), n),
        _ => describeFeedItem(n, (k) => s[k]),
      };

  /// Ref 15 puts the order number in the title of the new and completed cards.
  String _numbered(String title, FeedItem n) => n.orderNumber == null ? title : '$title №${n.orderNumber}';

  String _subtitle(Strings s, FeedItem n) => switch (n.action) {
        'create' => s['ntfSubService'].replaceAll('{title}', n.serviceTitle),
        'completion_confirmed' => s['ntfSubClientConfirmed'],
        _ when n.action == 'complete' || n.action.startsWith('payment_') || n.orderNumber == null => n.serviceTitle,
        _ => '№${n.orderNumber} · ${n.serviceTitle}',
      };

  ({IconData icon, Color medallionBg, Color iconColor, Color? cardBg}) _kind(FeedItem n) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return switch (n.action) {
      _ when n.action.startsWith('payment_') => (
          icon: Icons.payments_outlined,
          medallionBg: dark ? BizColors.brandSurfaceDark : BizColors.brandSurface,
          iconColor: BizColors.brand,
          cardBg: null,
        ),
      'create' => (
          icon: Icons.event_available_outlined,
          medallionBg: dark ? BizColors.brandSurfaceDark : BizColors.brandSurface,
          iconColor: BizColors.brand,
          cardBg: null,
        ),
      'complete' || 'completion_confirmed' || 'accept' => (
          icon: Icons.check_circle_outline,
          medallionBg: dark ? const Color(0xFF123524) : BizColors.successSurface,
          iconColor: BizColors.successStrong,
          cardBg: dark ? const Color(0xFF10231A) : const Color(0xFFEAF9F0),
        ),
      'confirm' => (
          icon: Icons.schedule_outlined,
          medallionBg: dark ? BizColors.warningSurfaceDark : BizColors.warningSurface,
          iconColor: const Color(0xFFEA8A00),
          cardBg: dark ? const Color(0xFF2A2118) : const Color(0xFFFEF3E2),
        ),
      _ when n.action.startsWith('dispute_') => (
          icon: Icons.error_outline,
          medallionBg: dark ? BizColors.dangerSurfaceDark : BizColors.dangerSurface,
          iconColor: BizColors.danger,
          cardBg: dark ? const Color(0xFF2A1E22) : const Color(0xFFFDF0F0),
        ),
      'review' => (
          icon: Icons.star_outline,
          medallionBg: dark ? BizColors.brandSurfaceDark : BizColors.brandSurface,
          iconColor: BizColors.brand,
          cardBg: null,
        ),
      _ => (
          icon: Icons.notifications_outlined,
          medallionBg: dark ? BizColors.brandSurfaceDark : BizColors.brandSurface,
          iconColor: BizColors.brand,
          cardBg: null,
        ),
    };
  }

  Widget _pill(Strings s, _NtfFilter filter, String label, Key key, {bool unreadDot = false}) {
    final theme = Theme.of(context);
    final selected = _filter == filter;
    return Padding(
      padding: const EdgeInsets.only(right: ZSpace.sm),
      child: Material(
        color: selected ? theme.colorScheme.primary : theme.colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          key: key,
          borderRadius: BorderRadius.circular(999),
          onTap: () => setState(() => _filter = filter),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: 9),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Text(label, style: theme.textTheme.bodyMedium?.copyWith(color: selected ? theme.colorScheme.onPrimary : theme.colorScheme.onPrimaryContainer, fontWeight: FontWeight.w700)),
                if (unreadDot && !selected)
                  Positioned(
                    top: -2,
                    right: -8,
                    child: Container(
                      key: const Key('ntf-orders-dot'),
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(shape: BoxShape.circle, color: BizColors.alert),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _filtersBar(Strings s) {
    final hasUnread = (_feed?.items ?? const []).any(_isUnread);
    // Ref 15 spreads the pills over the full width; narrow or large-text screens scroll.
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: ConstrainedBox(
        constraints: BoxConstraints(minWidth: constraints.maxWidth),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        _pill(s, _NtfFilter.all, s['disputeAll'], const Key('ntf-filter-all')),
        _pill(s, _NtfFilter.orders, s['ntfFilterOrders'], const Key('ntf-filter-orders'), unreadDot: hasUnread),
        _pill(s, _NtfFilter.company, s['ntfFilterCompany'], const Key('ntf-filter-company')),
        _pill(s, _NtfFilter.system, s['ntfFilterSystem'], const Key('ntf-filter-system')),
      ]),
      ),
    ),
    );
  }

  Widget _card(Strings s, FeedItem n) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final kind = _kind(n);
    String p2(int v) => v.toString().padLeft(2, '0');
    return BizCard(
      key: Key('notification-${n.id}'),
      padding: EdgeInsets.zero,
      child: InkWell(
        onTap: () => _open(n),
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: kind.medallionBg, borderRadius: BorderRadius.circular(14)),
                child: Icon(kind.icon, color: kind.iconColor, size: 22),
              ),
              const SizedBox(width: ZSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_title(s, n), maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(_subtitle(s, n), maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall?.copyWith(color: colors.muted)),
                  ],
                ),
              ),
              const SizedBox(width: ZSpace.sm),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('${p2(n.at.hour)}:${p2(n.at.minute)}', style: theme.textTheme.bodySmall?.copyWith(color: colors.muted)),
                  if (_isUnread(n)) ...[
                    const SizedBox(height: ZSpace.xs),
                    Container(
                      key: Key('notification-unread-${n.id}'),
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(shape: BoxShape.circle, color: BizColors.alert),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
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
      appBar: BizAppBar(
        title: Text(s['notificationsTitle']),
        bottom: _filtersBar(s),
        bottomHeight: 48,
      ),
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
          child: FilledButton.tonal(
            key: const Key('notifications-mark-all'),
            onPressed: _feed == null ? null : _markAll,
            child: Text(s['ntfMarkAllRead'], textAlign: TextAlign.center),
          ),
        ),
        Expanded(child: _list(s, feed, filtered, sections)),
      ]),
    );
  }

  Widget _list(Strings s, Object? feed, List<FeedItem> filtered, List<(String, List<FeedItem>)> sections) => _failed

          ? ZErrorState(key: const Key('notifications-failed'), title: s['notificationsFailed'], message: s['loadFailedBody'], retryLabel: s['retry'], onRetry: _load)
          : feed == null
              ? ListView(padding: const EdgeInsets.all(ZSpace.md), children: [for (var i = 0; i < 4; i++) const Padding(padding: EdgeInsets.only(bottom: 10), child: ZSkeleton(height: 72))])
              : filtered.isEmpty
                  ? ZEmptyState(key: const Key('notifications-empty'), title: s['notificationsEmptyTitle'], message: s['notificationsEmptyBody'])
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView(
                        key: const Key('notifications'),
                        padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, ZSpace.xl),
                        children: [
                          for (final (label, items) in sections) ...[
                            Padding(
                              padding: const EdgeInsets.only(top: ZSpace.md, bottom: ZSpace.sm),
                              child: Text(label, key: Key('ntf-section-$label'), style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                            ),
                            for (final n in items)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: _card(s, n),
                              ),
                          ],
                        ],
                      ),
                    );
}
