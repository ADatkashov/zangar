import 'package:material_ui/material_ui.dart';
import 'package:zangar_realtime/zangar_realtime.dart';
import 'package:zangar_design/zangar_design.dart';

import '../events/events_api.dart';
import '../events/events_screen.dart';
import '../notifications/control_notifications_api.dart';
import '../orders/orders_api.dart';
import '../realtime/live.dart';
import '../shell/control_destination.dart';
import 'paged_view.dart' show LoadFailure;
import 'order_detail_screen.dart';
import 'strings.dart';
import 'v2_list.dart';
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

  String _when(DateTime t) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(t.day)}.${two(t.month)} ${two(t.hour)}:${two(t.minute)}';
  }

  @override
  Widget build(BuildContext context) => RealtimeRefresh(topics: LiveTopics.everything, onRefresh: _load, child: _screen(context));

  Widget _screen(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final feed = _feed;
    final orders = widget.orders;
    if (feed == null) {
      final error = _error;
      return Scaffold(
        body: error == null
            ? const Center(child: CircularProgressIndicator())
            : LoadFailure(key: const Key('ntf-failed'), error: error, onRetry: _load),
      );
    }
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          key: const Key('ntf-list'),
          padding: const EdgeInsets.all(ZSpace.md),
          children: [
            if (feed.unread > 0) ...[
              SoftButton(key: const Key('ntf-read-all'), label: s['ntfMarkRead'], onPressed: _busy ? null : _markAll),
              const SizedBox(height: ZSpace.sm),
            ],
            if (feed.items.isEmpty)
              ZStateView(key: const Key('ntf-empty'), icon: Icons.notifications_none, title: s['ntfEmpty'], message: s['ntfEmptyBody'])
            else
              for (final n in feed.items)
                V2Row(
                  key: Key('ntf-${n.id}'),
                  leading: const IconTile(icon: Icons.notifications_none),
                  title: _title(s, n),
                  subtitle: '${n.serviceTitle} · ${_when(n.at)}',
                  trailing: n.read ? null : Icon(Icons.circle, size: 9, color: z.primary, semanticLabel: s['ntfUnread']),
                  onTap: () => _open(n),
                ),
            if (orders is EventsApi)
              Align(
                child: TextButton(
                  key: const Key('ntf-events'),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => EventsScreen(api: orders as EventsApi)),
                  ),
                  child: Text(s['ntfOpenEvents']),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
