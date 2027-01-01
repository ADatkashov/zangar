import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'job_screen.dart';
import 'load_error_state.dart';
import 'pro_chrome.dart';
import 'pro_v31.dart';
import 'strings.dart';

ZV31Glyph _glyph(String action) => switch (action) {
  'assign' || 'create' => ZV31Glyph.bell,
  'reschedule' => ZV31Glyph.calendar,
  'cancel' || 'decline' || 'estimate_rejected' => ZV31Glyph.errorCircle,
  'estimate_approved' || 'completion_confirmed' || 'complete' => ZV31Glyph.checkCircle,
  'review' => ZV31Glyph.star,
  final a when paymentFeedActions.contains(a) => ZV31Glyph.list,
  final a when a.startsWith('dispute_') => ZV31Glyph.alert,
  _ => ZV31Glyph.info,
};

/// «только что», «5 мин назад», «2 ч назад» for today's events; «вчера» and the date for older ones.
String proFeedAge(Strings s, DateTime at, DateTime now) {
  final days = DateTime(now.year, now.month, now.day).difference(DateTime(at.year, at.month, at.day)).inDays;
  if (days == 1) return s['periodYesterday'].toLowerCase();
  if (days > 1) return formatDay(s.lang, at);
  final minutes = now.difference(at).inMinutes;
  if (minutes < 1) return s['ntfJustNow'];
  return minutes < 60
      ? s['ntfMinAgo'].replaceAll('{n}', '$minutes')
      : s['ntfHoursAgo'].replaceAll('{n}', '${minutes ~/ 60}');
}

/// Pro notification centre (`Pro / Profile / notifications`): one row per server event, newest first, and «mark as
/// read» in the bottom zone while the server reports unread events. No actor identity is carried by the feed.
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
  bool _marking = false;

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
      _show(f);
    } catch (e) {
      if (!mounted) return;
      showRefreshFailed(context, e, _feed);
      setState(() {
        _failed = true;
        _offline = e is JobsApiException && e.offline;
      });
    }
  }

  void _show(Feed f) => setState(() {
    _feed = f;
    _failed = false;
  });

  Future<void> _refresh() async {
    final f = await widget.load();
    if (mounted) _show(f);
  }

  Future<void> _markRead() async {
    final shown = _feed;
    if (shown == null) return;
    setState(() => _marking = true);
    try {
      await widget.markRead();
      if (mounted) _show(Feed(unread: 0, items: shown.items));
    } catch (e) {
      if (mounted) showRefreshFailed(context, e, shown);
    } finally {
      if (mounted) setState(() => _marking = false);
    }
  }

  @override
  Widget build(BuildContext context) => ProV31(
    child: RealtimeRefresh(
      topics: const {
        RealtimeTopics.order,
        RealtimeTopics.payment,
        RealtimeTopics.review,
        RealtimeTopics.chat,
        RealtimeTopics.notification,
      },
      onRefresh: _refresh,
      child: Builder(builder: _page),
    ),
  );

  Widget _page(BuildContext context) {
    final s = Strings.of(context);
    final feed = _feed;
    final theme = Theme.of(context);
    final z = ZV31.of(context);
    return Scaffold(
      // `V3/AppBar` Back: a plain arrow and a centred title.
      appBar: AppBar(
        centerTitle: true,
        automaticallyImplyLeading: false,
        leading: Theme(
          data: theme.copyWith(
            actionIconTheme: ActionIconThemeData(
              backButtonIconBuilder: (context) => ZV31Icon(
                ZV31Glyph.arrowLeft,
                color: z.ink,
                semanticLabel: MaterialLocalizations.of(context).backButtonTooltip,
              ),
            ),
          ),
          child: const BackButton(key: Key('ntf-back')),
        ),
        title: Text(s['notificationsTitle'], maxLines: 2, overflow: TextOverflow.ellipsis, style: ZV31Text.subtitle.copyWith(color: z.ink)),
      ),
      body: _content(s, feed),
      bottomNavigationBar: feed == null || feed.unread == 0
          ? null
          : SafeArea(
              minimum: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              child: OutlinedButton(
                key: const Key('ntf-mark-read'),
                onPressed: _marking ? null : _markRead,
                child: Text(s['ntfMarkRead'], textAlign: TextAlign.center),
              ),
            ),
    );
  }

  Widget _content(Strings s, Feed? feed) {
    if (_failed && feed == null) {
      return ZStateView(
        key: const Key('notifications-failed'),
        icon: Icons.cloud_off_outlined,
        title: _offline ? s['offlineTitle'] : s['notificationsFailed'],
        message: _offline ? s['offlineBody'] : null,
        actionLabel: s['retry'],
        onAction: _load,
      );
    }
    if (feed == null) {
      return ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [for (var i = 0; i < 4; i++) const Padding(padding: EdgeInsets.only(bottom: 10), child: ZSkeleton(height: 72))],
      );
    }
    if (feed.items.isEmpty) return _empty(s);
    final shown = [...feed.items]..sort((a, b) => b.at.compareTo(a.at));
    final now = CityTime.now();
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        key: const Key('notifications'),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        itemCount: shown.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, i) => _row(s, shown[i], now),
      ),
    );
  }

  Widget _empty(Strings s) => Builder(
    builder: (context) {
      final z = ZV31.of(context);
      return SingleChildScrollView(
        key: const Key('notifications-empty'),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            const ExcludeSemantics(
              child: SizedBox(height: 188, child: FittedBox(child: ProBellStateIllustration())),
            ),
            const SizedBox(height: 20),
            Semantics(
              header: true,
              child: Text(s['ntfEmptyTitle'], textAlign: TextAlign.center, style: ZV31Text.section.copyWith(color: z.ink)),
            ),
            Text(s['ntfEmptyBody'], textAlign: TextAlign.center, style: ZV31Text.body.copyWith(color: z.inkMuted)),
          ],
        ),
      );
    },
  );

  /// A new order names its number in the title and the service under it; other events keep the number under it.
  Widget _row(Strings s, FeedItem n, DateTime now) {
    final number = n.orderNumber == null ? null : '№${n.orderNumber}';
    final assigned = n.action == 'assign';
    final text = describeProFeedItem(n, (k) => s[k]);
    return ZV31ListRow(
      key: Key('notification-${n.id}'),
      icon: _glyph(n.action),
      title: assigned && number != null ? '$text $number' : text,
      subtitle: '${assigned ? n.serviceTitle : number ?? n.serviceTitle} · ${proFeedAge(s, n.at, now)}',
      onTap: widget.api == null ? null : () => _openJob(n),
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
}

/// Booking events of the direct payment (ADR 019); the shared feed describer does not know them yet.
const paymentFeedActions = [
  'payment_claimed', 'payment_confirmed', 'payment_rejected',
  'payment_return_requested', 'payment_return_sent', 'payment_return_rejected',
];

String describeProFeedItem(FeedItem n, String Function(String key) text) =>
    paymentFeedActions.contains(n.action) ? text('ntf_${n.action}') : describeFeedItem(n, text);
