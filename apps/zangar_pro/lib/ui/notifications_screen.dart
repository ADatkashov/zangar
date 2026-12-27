import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'job_card.dart' show relativeDay;
import 'job_screen.dart';
import 'load_error_state.dart';
import 'pro_chrome.dart';
import 'strings.dart';

enum _Cat { all, orders, schedule, system }

_Cat _catOf(FeedItem n) => switch (n.action) {
  'reschedule' => _Cat.schedule,
  'review' || 'dispute_opened' || 'completion_confirmed' => _Cat.system,
  final a when paymentFeedActions.contains(a) => _Cat.system,
  _ when n.action.startsWith('dispute_') => _Cat.system,
  _ => _Cat.orders,
};

/// Pro notification centre (refs 15 and 84): title, category chips with counts, day groups, unread-tinted cards;
/// the empty state is the bell illustration. Opening marks everything read on the server; the cards keep their
/// unread look for this visit. No actor identity is carried by the feed.
class ProNotificationsScreen extends StatefulWidget {
  const ProNotificationsScreen({
    super.key,
    required this.load,
    required this.markRead,
    this.api,
    this.openBookingId,
  });
  final Future<Feed> Function() load;

  /// Set when opened from a tapped push: the job it names is opened once the screen is shown.
  final String? openBookingId;
  final Future<void> Function() markRead;

  /// When set, tapping a card opens that booking's job (resolved fresh via
  /// [JobsApi.list], like the review detail does). Null keeps cards inert
  /// (standalone captures/tests).
  final JobsApi? api;

  @override
  State<ProNotificationsScreen> createState() => _ProNotificationsScreenState();
}

class _ProNotificationsScreenState extends State<ProNotificationsScreen> {
  Feed? _feed;
  bool _failed = false;
  bool _offline = false;
  _Cat _cat = _Cat.all;

  /// Cards that arrived unread keep that look for this visit, also across silent re-reads.
  final _unreadHere = <int>{};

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
      final f = await widget.load();
      if (!mounted) return;
      await _show(f);
    } catch (e) {
      if (!mounted) return;
      showRefreshFailed(context, e, _feed);
      setState(() {
        _failed = true;
        _offline = e is JobsApiException && e.offline;
      });
    }
  }

  Future<void> _show(Feed f) async {
    _unreadHere.addAll([for (final n in f.items) if (!n.read) n.id]);
    setState(() {
      _feed = f;
      _failed = false;
    });
    if (f.unread > 0) {
      try {
        await widget.markRead();
      } catch (_) {
        // the badge simply stays until the next visit
      }
    }
  }

  Future<void> _refresh() async {
    final f = await widget.load();
    if (mounted) await _show(f);
  }

  String _label(Strings s, _Cat c) => switch (c) {
    _Cat.all => s['ntfAll'],
    _Cat.orders => s['tabOrders'],
    _Cat.schedule => s['tabSchedule'],
    _Cat.system => s['ntfSystem'],
  };

  IconData _icon(_Cat c) => switch (c) {
    _Cat.orders => Icons.work_outline,
    _Cat.schedule => Icons.calendar_today_outlined,
    _Cat.system => Icons.info_outline,
    _Cat.all => Icons.notifications_none,
  };

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final feed = _feed;
    Widget body;
    if (_failed && feed == null) {
      body = ZStateView(
        key: const Key('notifications-failed'),
        icon: Icons.cloud_off_outlined,
        title: _offline ? s['offlineTitle'] : s['notificationsFailed'],
        message: _offline ? s['offlineBody'] : null,
        actionLabel: s['retry'],
        onAction: _load,
      );
    } else if (feed == null) {
      body = ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [for (var i = 0; i < 4; i++) const Padding(padding: EdgeInsets.only(bottom: 10), child: ZSkeleton(height: 72))],
      );
    } else if (feed.items.isEmpty) {
      body = ProCenteredState(
        key: const Key('notifications-empty'),
        titleSize: 22,
        illustration: const ProBellStateIllustration(),
        title: s['ntfEmptyTitle'],
        message: s['ntfEmptyBody'],
      );
    } else {
      final all = feed.items;
      int count(_Cat c) => c == _Cat.all ? all.length : all.where((n) => _catOf(n) == c).length;
      final shown = [for (final n in all) if (_cat == _Cat.all || _catOf(n) == _cat) n]..sort((a, b) => b.at.compareTo(a.at));
      final rows = <Object>[];
      String? last;
      final now = CityTime.now();
      final today = DateTime(now.year, now.month, now.day);
      for (final n in shown) {
        final d = DateTime(n.at.year, n.at.month, n.at.day);
        final diff = today.difference(d).inDays;
        final g = diff == 0 ? s['periodToday'] : (diff == 1 ? s['periodYesterday'] : formatDay(s.lang, n.at));
        if (g != last) {
          rows.add(g);
          last = g;
        }
        rows.add(n);
      }
      body = RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          key: const Key('notifications'),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final c in _Cat.values) ...[
                    ChoiceChip(
                      key: Key('ntf-cat-${c.name}'),
                      selected: _cat == c,
                      onSelected: (_) => setState(() => _cat = c),
                      showCheckmark: false,
                      avatar: c == _Cat.all ? null : Icon(_icon(c), size: 16, color: _cat == c ? Colors.white : z.ink),
                      label: Text('${_label(s, c)} (${count(c)})'),
                      labelStyle: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _cat == c ? Colors.white : z.ink),
                      visualDensity: VisualDensity.compact,
                      labelPadding: const EdgeInsets.symmetric(horizontal: 2),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      selectedColor: ProPalette.emerald,
                      backgroundColor: z.card,
                      side: BorderSide(color: z.outline.withValues(alpha: 0.5)),
                      shape: const StadiumBorder(),
                    ),
                    const SizedBox(width: 6),
                  ],
                ],
              ),
            ),
            for (final r in rows)
              if (r is String)
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 18, 0, 8),
                  child: Text(r, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: z.muted)),
                )
              else
                _card(context, s, z, dark, r as FeedItem),
          ],
        ),
      );
    }
    return RealtimeRefresh(
      topics: const {
        RealtimeTopics.order,
        RealtimeTopics.payment,
        RealtimeTopics.review,
        RealtimeTopics.chat,
        RealtimeTopics.notification,
      },
      onRefresh: _refresh,
      child: _page(s, z, body),
    );
  }

  Widget _page(Strings s, ZangarColors z, Widget body) {
    return Scaffold(
      appBar: AppBar(toolbarHeight: 58, title: const ProBrandRow(), centerTitle: false),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 16, 8),
            child: Row(
              children: [
                BackButton(key: const Key('ntf-back')),
                Expanded(
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.2,
                    child: Text(s['notificationsTitle'], style: TextStyle(fontFamily: 'Manrope', fontSize: 28, fontWeight: FontWeight.w800, color: z.ink, height: 1.2)),
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: body),
        ],
      ),
    );
  }

  Future<void> _openJob(FeedItem n) => _openBooking(n.bookingId);

  Future<void> _openBooking(String? bookingId) async {
    final api = widget.api;
    if (api == null || bookingId == null) return;
    try {
      final jobs = await api.list();
      final job = jobs.where((j) => j.id == bookingId).firstOrNull;
      if (job == null || !mounted) return;
      await Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => JobScreen(job: job, api: api)));
    } catch (_) {
      // the feed stays readable; the jobs tab surfaces load errors itself
    }
  }

  Widget _card(BuildContext context, Strings s, ZangarColors z, bool dark, FeedItem n) {
    final unread = !n.read || _unreadHere.contains(n.id);
    final cat = _catOf(n);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        key: Key('notification-${n.id}'),
        decoration: BoxDecoration(
          color: unread ? (dark ? ProPalette.tileDark : ProPalette.tileSelected) : z.card,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: dark ? 0.25 : 0.06), blurRadius: 10, offset: const Offset(0, 2))],
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: widget.api == null ? null : () => _openJob(n),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(shape: BoxShape.circle, color: dark ? ProPalette.tileDark : ProPalette.tileMint),
              child: Icon(_icon(cat == _Cat.all ? _Cat.orders : cat), color: ProPalette.emerald, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(describeProFeedItem(n, (k) => s[k]), style: TextStyle(fontFamily: 'Manrope', fontSize: 15, fontWeight: FontWeight.w800, color: z.ink, height: 1.25)),
                  const SizedBox(height: 2),
                  Text(
                    n.orderNumber == null
                        ? n.serviceTitle
                        : '${s['orderNumberLabel']} №${n.orderNumber} · ${n.serviceTitle}',
                    style: TextStyle(fontSize: 13.5, color: z.ink, height: 1.3),
                  ),
                  // Ref 15: the reschedule card carries the new time as its
                  // second line (event detail = the new slot ISO, API 1.78.0).
                  if (n.action == 'reschedule' && n.detail != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      _rescheduleLine(s, n.detail!),
                      style: TextStyle(fontSize: 13, color: z.muted, height: 1.3),
                    ),
                  ],
                  // Ref 15: the assignment card carries the destination address
                  // as its second line (other kinds stay one-line summaries).
                  if (n.action == 'assign' && n.street != null)
                    Text(
                      (n.apartment == null || n.apartment!.isEmpty || n.apartment == '-')
                          ? n.street!
                          : '${n.street}, ${n.apartment}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: z.muted, height: 1.3),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(hhmmOf(n.at), style: TextStyle(fontSize: 13.5, color: z.muted)),
                const SizedBox(height: 8),
                if (unread) Container(width: 9, height: 9, decoration: const BoxDecoration(color: ProPalette.emerald, shape: BoxShape.circle)),
              ],
            ),
          ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Booking events of the direct payment (ADR 019); the shared feed describer does not know them yet.
const paymentFeedActions = [
  'payment_claimed', 'payment_confirmed', 'payment_rejected',
  'payment_return_requested', 'payment_return_sent', 'payment_return_rejected',
];

String describeProFeedItem(FeedItem n, String Function(String key) text) =>
    paymentFeedActions.contains(n.action) ? text('ntf_${n.action}') : describeFeedItem(n, text);

String hhmmOf(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// «Завтра, 17 дек в 14:00» from the reschedule event detail (new slot ISO);
/// the raw detail when it does not parse (older servers).
String _rescheduleLine(Strings s, String detail) {
  final when = CityTime.tryParse(detail);
  if (when == null) return detail;
  return '${relativeDay(s, when)} ${s['rescheduleAtTime']} ${hhmmOf(when)}';
}
