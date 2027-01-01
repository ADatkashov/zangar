import 'package:material_ui/material_ui.dart';
import 'package:zangar_realtime/zangar_realtime.dart';
import 'package:zangar_design/zangar_design.dart';

import '../events/events_api.dart';
import '../events/events_screen.dart';
import 'settings/settings_common.dart';
import '../notifications/control_notifications_api.dart';
import '../orders/orders_api.dart';
import '../realtime/live.dart';
import '../shell/control_destination.dart';
import 'paged_view.dart' show LoadFailure;
import 'localization/settings_v31_loc.dart';
import 'order_detail_screen.dart';
import 'settings/v31_parts.dart';
import 'strings.dart';
import 'wire_errors.dart';

/// The operator's own alerts (Control Design V2): opened disputes and reported problems, newest first.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, required this.api, required this.orders});
  final ControlNotificationsApi api;
  final ControlOrdersApi orders;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  ControlNoticeFeed? _feed;
  Object? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final feed = await widget.api.notifications();
      if (mounted) {
        setState(() {
          _feed = feed;
          _error = null;
        });
      }
    } on Object catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  void _fail(Object e) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(wireErrorText(context, e))));
  }

  Future<void> _markAll() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.api.markAllRead();
      await _load();
    } on Object catch (e) {
      _fail(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _open(ControlNotice n) async {
    try {
      final all = await widget.orders.list();
      final found = all.where((o) => o.id == n.bookingId).firstOrNull;
      if (!mounted) return;
      if (found == null) {
        _fail(StateError('order not listed'));
        return;
      }
      await Navigator.of(context).push(MaterialPageRoute<void>(
        settings: ControlDestination.orderRoute(found.id),
        builder: (_) => OrderDetailScreen(order: found, api: widget.orders),
      ));
    } on Object catch (e) {
      _fail(e);
    }
  }

  String _title(Strings s, ControlNotice n) {
    final kind = s[switch (n.action) {
      'dispute_opened' => 'ntfDispute',
      'problem_reported' => 'ntfProblem',
      _ => 'ntfOther',
    }];
    return n.orderNumber == null ? kind : '$kind · ${n.orderNumber}';
  }

  /// `09:41` today, `вчера, 14:50`, otherwise the date.
  String _when(DateTime at) {
    final t = at.toLocal();
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final time = '${two(t.hour)}:${two(t.minute)}';
    final days = DateTime(now.year, now.month, now.day).difference(DateTime(t.year, t.month, t.day)).inDays;
    return switch (days) {
      0 => time,
      1 => '${SettingsV31Strings.of(context)['yesterday']}, $time',
      _ => formatWhen(Strings.of(context).lang, t),
    };
  }

  @override
  Widget build(BuildContext context) => RealtimeRefresh(
    topics: LiveTopics.everything,
    onRefresh: _load,
    child: v31Scope(_screen),
  );

  Widget _row(BuildContext context, ControlNotice n, bool compact) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final when = [_when(n.at), if (!n.read) SettingsV31Strings.of(context)['unread']].join(' · ');
    return V31ListRow(
      key: Key('ntf-${n.id}'),
      leading: V31IconTile(switch (n.action) {
        'dispute_opened' => Icons.verified_user_outlined,
        'problem_reported' => Icons.warning_amber_outlined,
        _ => Icons.notifications_none,
      }),
      title: _title(s, n),
      subtitle: compact ? '${n.serviceTitle}\n$when' : n.serviceTitle,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          if (!compact) Text(when, style: (n.read ? ZV31Text.body : ZV31Text.bodyStrong).copyWith(color: z.ink)),
          Icon(Icons.chevron_right, size: 20, color: z.inkMuted),
        ],
      ),
      onTap: () => _open(n),
    );
  }

  Widget _screen(BuildContext context) {
    final s = Strings.of(context);
    final own = SettingsV31Strings.of(context);
    final z = ZV31.of(context);
    final feed = _feed;
    final orders = widget.orders;
    if (feed == null) {
      final error = _error;
      return Scaffold(
        backgroundColor: z.bg,
        body: error == null
            ? ZV31Skeleton(label: own['tabNotices'], hero: false)
            : LoadFailure(key: const Key('ntf-failed'), error: error, onRetry: _load),
      );
    }
    return Scaffold(
      backgroundColor: z.bg,
      body: RefreshIndicator(
        onRefresh: _load,
        child: LayoutBuilder(
          builder: (context, box) {
            final compact = box.maxWidth < 600;
            return ListView(
              key: const Key('ntf-list'),
              padding: EdgeInsets.all(compact ? ZSpace.md : ZSpace.lg),
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        V31TabChip(
                          label: feed.unread > 0 ? '${own['tabNotices']} · ${feed.unread}' : own['tabNotices'],
                          selected: true,
                          onTap: _load,
                        ),
                        if (orders is EventsApi)
                          V31TabChip(
                            key: const Key('ntf-events'),
                            label: own['tabEvents'],
                            selected: false,
                            onTap: () {
                              final page = SettingsChrome.around(context, EventsScreen(api: orders as EventsApi));
                              Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
                            },
                          ),
                      ],
                    ),
                    if (feed.unread > 0)
                      TextButton.icon(
                        key: const Key('ntf-read-all'),
                        onPressed: _busy ? null : _markAll,
                        icon: const Icon(Icons.check, size: 18),
                        label: Text(s['ntfMarkRead']),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                if (feed.items.isEmpty)
                  ZV31State.empty(key: const Key('ntf-empty'), title: s['ntfEmpty'], body: s['ntfEmptyBody'])
                else
                  V31Pane(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    child: Column(
                      children: [
                        for (final (i, n) in feed.items.indexed) ...[
                          if (i > 0) Divider(height: 1, color: z.divider),
                          _row(context, n, compact),
                        ],
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
