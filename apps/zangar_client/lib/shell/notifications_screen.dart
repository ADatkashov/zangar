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
/// Opening the screen marks them as read on the server (badge clears); the unread dots keep
/// the at-open snapshot for this visit, so the frame's "read all" action has nothing to do here.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  Set<int> _unreadAtOpen = const {};
  Set<String> _unreadNotices = const {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final center = ShellScope.of(context).notifications;
      final registry = VerticalScope.read(context);
      final lang = Strings.of(context).lang;
      await Future.wait([center.load(), registry.refresh(lang, signedIn: true)]);
      if (!mounted) return;
      setState(() => _unreadAtOpen = {for (final n in center.items) if (!n.read) n.id});
      _unreadNotices = {for (final m in registry.modules) for (final n in m.notices(Strings(lang))) if (!n.read) n.id};
      await center.markAllRead();
      for (final m in registry.modules) {
        await m.markNoticesRead();
      }
    });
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
        children: _children(s, center, notices),
      ),
    );
  }

  List<Widget> _children(Strings s, NotificationCenter center, List<VerticalNotice> notices) {
    if (center.loadFailed && center.items.isEmpty && notices.isEmpty) { // a failed re-read keeps the list
      return [StateMessage(key: const Key('notifications-failed'), icon: Icons.cloud_off_outlined, title: s['notificationsFailed'], actionLabel: s['retry'], onAction: center.load)];
    }
    if (center.items.isEmpty && notices.isEmpty) {
      return [if (!center.loading) StateMessage(key: const Key('notifications-empty'), icon: Icons.notifications_none, title: s['notificationsEmptyTitle'], body: s['notificationsEmptyBody'])];
    }
    final entries = <(DateTime, Widget Function())>[
      for (final n in center.items) (n.at, () => _row(n)),
      for (final n in notices) (n.at, () => _noticeRow(n)),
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
      for (final (label, rows) in groups) ...[
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 14),
          child: Semantics(header: true, child: Text(label, style: Theme.of(context).textTheme.titleMedium)),
        ),
        AccountCard(children: rows),
        const SizedBox(height: 8),
      ],
    ];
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

  Widget _noticeRow(VerticalNotice n) => NoticeRow(notice: n, unread: _unreadNotices.contains(n.id) || !n.read);

  Widget _row(AppNotification n) {
    final (title, line) = _text(n, Strings.of(context));
    return AccountRow(
      key: Key('notification-${n.id}'),
      icon: _icon(n),
      label: title,
      value: line,
      dot: _unreadAtOpen.contains(n.id) || !n.read, // also what arrived while open
      onTap: () => _open(n),
    );
  }
}
