import 'package:material_ui/material_ui.dart';

import 'components.dart';
import 'states.dart';
import 'tokens.dart';

/// One event the server reports for a working role (`/partner/notifications`, `/pro/notifications`). No actor identity is carried.
class FeedItem {
  const FeedItem({required this.id, required this.bookingId, required this.serviceTitle, required this.action, required this.status, required this.at, required this.read, this.orderNumber, this.street, this.apartment, this.detail});
  final int id;
  final String bookingId;
  final String serviceTitle;
  final String action;
  final String status;
  final DateTime at;
  final bool read;

  /// Human order number (Z-…), API 1.72.0; null on older servers.
  final String? orderNumber;

  /// Booking address as the requesting side sees it, API 1.75.0; null on older servers.
  final String? street;
  final String? apartment;

  /// Event detail (for reschedule: the new slot ISO), API 1.78.0; null when the event carries none.
  final String? detail;

  /// The wire time carries the Almaty offset; the wall clock of the job is shown as is (same rule as the order lists).
  static FeedItem fromJson(Map<String, dynamic> j) {
    final iso = j['at'] as String;
    final m = RegExp(r'^(\d{4})-(\d\d)-(\d\d)T(\d\d):(\d\d)').firstMatch(iso)!;
    return FeedItem(
      id: (j['id'] as num).toInt(),
      bookingId: j['bookingId'] as String,
      serviceTitle: j['serviceTitle'] as String,
      action: j['action'] as String,
      status: j['status'] as String,
      at: DateTime(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!), int.parse(m[4]!), int.parse(m[5]!)),
      read: (j['read'] as bool?) ?? false,
      orderNumber: j['orderNumber'] as String?,
      street: j['street'] as String?,
      apartment: j['apartment'] as String?,
      detail: j['detail'] as String?,
    );
  }
}

class Feed {
  const Feed({required this.unread, required this.items});
  final int unread;
  final List<FeedItem> items;

  static Feed fromJson(Map<String, dynamic> j) => Feed(
        unread: (j['unread'] as num).toInt(),
        items: [for (final i in j['items'] as List<dynamic>) FeedItem.fromJson(i as Map<String, dynamic>)],
      );
}

/// Server-backed notification list for Business and Pro. The app passes the transport and the (localised) texts. Opening the list marks
/// everything read on the server; the items keep their "new" look for this visit.
class NotificationsView extends StatefulWidget {
  const NotificationsView({
    super.key,
    required this.load,
    required this.markRead,
    required this.title,
    required this.describe,
    required this.formatWhen,
    required this.emptyTitle,
    required this.emptyBody,
    required this.failedText,
    required this.retryLabel,
    this.onOpen,
  });
  final Future<Feed> Function() load;
  final Future<void> Function() markRead;
  final String title;
  final String Function(FeedItem) describe;
  final String Function(DateTime) formatWhen;
  final String emptyTitle;
  final String emptyBody;
  final String failedText;
  final String retryLabel;
  final void Function(FeedItem)? onOpen;

  @override
  State<NotificationsView> createState() => _NotificationsViewState();
}

class _NotificationsViewState extends State<NotificationsView> {
  Feed? _feed;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final f = await widget.load();
      if (!mounted) return;
      setState(() => _feed = f);
      if (f.unread > 0) {
        try {
          await widget.markRead();
        } catch (_) {
          // the badge simply stays until the next visit
        }
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final feed = _feed;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: _failed
          ? ZStateView(key: const Key('notifications-failed'), icon: Icons.cloud_off_outlined, title: widget.failedText, actionLabel: widget.retryLabel, onAction: _load)
          : feed == null
              ? ListView(padding: const EdgeInsets.all(ZSpace.md), children: [for (var i = 0; i < 4; i++) const Padding(padding: EdgeInsets.only(bottom: 10), child: ZSkeleton(height: 72))])
              : feed.items.isEmpty
                  ? ZStateView(key: const Key('notifications-empty'), icon: Icons.notifications_none, title: widget.emptyTitle, message: widget.emptyBody)
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView(
                        key: const Key('notifications'),
                        padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, ZSpace.xl),
                        children: [
                          for (final n in feed.items)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: ZCard(
                                key: Key('notification-${n.id}'),
                                onTap: widget.onOpen == null ? null : () => widget.onOpen!(n),
                                child: Row(children: [
                                  Icon(n.read ? Icons.notifications_none : Icons.notifications_active, color: n.read ? z.muted : z.primary),
                                  const SizedBox(width: ZSpace.md),
                                  Expanded(
                                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                      Text(n.serviceTitle, style: t.titleMedium),
                                      Text(widget.describe(n)),
                                      Text(widget.formatWhen(n.at), style: t.bodySmall?.copyWith(color: z.muted)),
                                    ]),
                                  ),
                                ]),
                              ),
                            ),
                        ],
                      ),
                    ),
    );
  }
}

/// Keys the app must provide (`ntf_<action>`) for [describeFeedItem]; unknown actions fall back to `ntf_generic`.
const feedActions = [
  'create', 'confirm', 'decline', 'cancel', 'assign', 'accept', 'depart', 'arrive', 'start', 'complete', 'reschedule',
  'estimate_proposed', 'estimate_withdrawn', 'estimate_approved', 'estimate_rejected', 'review', 'completion_confirmed', 'dispute_opened',
];

String describeFeedItem(FeedItem n, String Function(String key) text) =>
    feedActions.contains(n.action) ? text('ntf_${n.action}') : (n.action.startsWith('dispute_') ? text('ntf_dispute_decided') : text('ntf_generic'));
