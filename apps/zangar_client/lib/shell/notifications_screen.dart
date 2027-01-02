import 'package:material_ui/material_ui.dart';
import '../marketing/growth_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_widgets.dart';
import '../booking/models.dart';
import '../orders/order_history_screen.dart';
import '../orders/orders_widgets.dart' show statusText;
import '../ui/components.dart';
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatDayShort, formatTime;
import '../verticals/notice_row.dart';
import '../verticals/vertical_module.dart';
import 'notification_center.dart';
import 'scope.dart';

/// Status changes of the customer's own orders (from the server), grouped by day (V3.1 `127:104337`).
/// Opening the screen marks them as read on the server (badge clears), so the frame's "read all" action has nothing to
/// do here.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final center = ShellScope.of(context).notifications;
      final registry = VerticalScope.read(context);
      final lang = Strings.of(context).lang;
      await Future.wait([center.load(), registry.refresh(lang, signedIn: true)]);
    });
  }

  Future<void> _readAll() async {
    final registry = VerticalScope.read(context);
    await ShellScope.of(context).notifications.markAllRead();
    for (final m in registry.modules) {
      await m.markNoticesRead();
    }
  }

  Future<void> _open(AppNotification n) async {
    reportMarketingEvent(signedInGrowthOf(context), 'notification_opened',
        dedupeKey: marketingEventKey('no'), props: {'category': _paymentActions.contains(n.action) ? 'payment' : 'order'});
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => OrderHistoryScreen(orderId: n.bookingId)));
  }

  IconData _icon(AppNotification n) {
    if (_paymentActions.contains(n.action)) return Icons.account_balance_wallet_outlined;
    if (n.action == 'dispute_opened') return Icons.gavel_rounded;
    if (n.action == 'reschedule') return Icons.calendar_today_outlined;
    return switch (n.status) {
      BookingStatus.completed => Icons.check_rounded,
      BookingStatus.cancelled || BookingStatus.declined => Icons.cancel_outlined,
      BookingStatus.enRoute => Icons.send_outlined,
      BookingStatus.inProgress => Icons.build_outlined,
      BookingStatus.pending => Icons.schedule_rounded,
      BookingStatus.confirmed || BookingStatus.assigned || BookingStatus.accepted || BookingStatus.arrived => Icons.person_outline_rounded,
      null => Icons.notifications_none,
    };
  }

  String _groupLabel(Strings s, DateTime at) {
    final now = CityTime.now();
    final day = DateTime(at.year, at.month, at.day);
    final today = DateTime(now.year, now.month, now.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return s['notifToday'];
    if (diff == 1) return s['notifYesterday'];
    return formatDayShort(s.lang, at);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final center = ShellScope.of(context).notifications;
    final registry = VerticalScope.of(context);
    final notices = [for (final m in registry.modules) ...m.notices(s)];
    return ListenableBuilder(
      listenable: center,
      builder: (context, _) => AccountPage(
        title: s['notifications'],
        backLabel: s['detailsBack'],
        listKey: const Key('notifications'),
        children: _children(s, center, notices, center.unread + registry.unread > 0),
      ),
    );
  }

  List<Widget> _children(Strings s, NotificationCenter center, List<VerticalNotice> notices, bool unread) {
    if (center.loadFailed && center.items.isEmpty && notices.isEmpty) { // a failed re-read keeps the list
      return [StateMessage(key: const Key('notifications-failed'), icon: Icons.cloud_off_outlined, title: s['notificationsFailed'], actionLabel: s['retry'], onAction: center.load)];
    }
    if (center.items.isEmpty && notices.isEmpty) {
      return [if (!center.loading) StateMessage(key: const Key('notifications-empty'), icon: Icons.notifications_none, title: s['notificationsEmptyTitle'], body: s['notificationsEmptyBody'])];
    }
    final entries = <(DateTime, Widget Function())>[
      for (final n in center.items) (n.at, () => _row(n)),
      for (final n in notices) (n.at, () => NoticeRow(notice: n)),
    ];
    // Server order (newest first) holds until another direction has something to interleave.
    if (notices.isNotEmpty) entries.sort((a, b) => b.$1.compareTo(a.$1));
    final groups = <(String, List<Widget>)>[];
    for (final (at, row) in entries) {
      final group = _groupLabel(s, at);
      if (groups.isEmpty || groups.last.$1 != group) groups.add((group, []));
      groups.last.$2.add(row());
    }
    return [
      for (final (i, (label, rows)) in groups.indexed) ...[
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 14),
          child: _groupHeader(s, label, readAll: i == 0 && unread),
        ),
        AccountCard(children: rows),
        const SizedBox(height: 8),
      ],
    ];
  }

  /// V3.1 127:104337: "read all" stands on the first day's line, while there is something unread.
  Widget _groupHeader(Strings s, String label, {required bool readAll}) {
    final title = Semantics(header: true, child: Text(label, style: Theme.of(context).textTheme.titleMedium));
    if (!readAll) return title;
    return Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, children: [
      title,
      InkWell(
        key: const Key('notifications-read-all'),
        onTap: _readAll,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Text(s['markAllRead'], style: ZV31Text.label.copyWith(color: ZV31.of(context).primary)),
        ),
      ),
    ]);
  }

  static const _paymentActions = {
    'payment_claimed', 'payment_confirmed', 'payment_rejected', 'payment_return_requested', 'payment_return_sent', 'payment_return_rejected',
  };

  /// The event is the row's title; the order number and the time are under it.
  (String, String) _text(AppNotification n, Strings s) {
    final number = n.orderNumber?.trim() ?? '';
    final moved = n.action == 'reschedule' && n.detail != null ? CityTime.tryParse(n.detail) : null;
    if (moved != null) {
      final line = s['notificationMovedTo']
          .replaceAll('{n}', number.isEmpty ? n.bookingId : number)
          .replaceAll('{date}', formatDayShort(s.lang, moved))
          .replaceAll('{time}', formatTime(moved));
      return (s['notificationMoved'], line);
    }
    // Only the company's report reaches the customer's feed: the server drops their own events.
    if (n.action == 'dispute_opened') {
      final line = s['notificationDisputeLine'].replaceAll('{n}', number.isEmpty ? n.bookingId : number);
      return (s['notificationDisputeTitle'], '$line · ${formatTime(n.at)}');
    }
    final title = _paymentActions.contains(n.action)
        ? s['orEv_${n.action}']
        : n.status == null
            ? s['notificationGeneric']
            : statusText(s, n.status!);
    return (title, [if (number.isNotEmpty) '${s['order']} №$number', formatTime(n.at)].join(' · '));
  }

  Widget _row(AppNotification n) {
    final (title, line) = _text(n, Strings.of(context));
    return AccountRow(
      key: Key('notification-${n.id}'),
      icon: _icon(n),
      label: title,
      value: line,
      onTap: () => _open(n),
    );
  }
}
