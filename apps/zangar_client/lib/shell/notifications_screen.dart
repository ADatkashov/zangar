import 'package:material_ui/material_ui.dart';
import '../marketing/growth_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../booking/models.dart';
import '../orders/order_history_screen.dart';
import '../ui/components.dart';
import '../ui/status_label.dart';
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatDayShort, formatTime;
import '../verticals/notice_row.dart';
import '../verticals/vertical_module.dart';
import 'notification_center.dart';
import 'scope.dart';

/// Status changes of the customer's own orders (from the server), grouped by day (ref 18).
/// Opening the screen marks them as read on the server (badge clears); the unread dots keep
/// the at-open snapshot for this visit. Filter chips and event titles/bodies from the
/// reference need notification-type fields the contract does not carry yet — not faked.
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

  (IconData icon, Color bg, Color fg) _medallion(AppNotification n) {
    final z = ZangarColors.of(context);
    return switch (n.status) {
      BookingStatus.completed => (Icons.check_rounded, z.success.bg, z.success.fg),
      BookingStatus.cancelled || BookingStatus.declined => (Icons.cancel_outlined, z.danger.withValues(alpha: 0.10), z.danger),
      BookingStatus.inProgress => (Icons.build_outlined, ZHomeColors.of(context).tile, ZHomeColors.of(context).icon),
      BookingStatus.pending => (Icons.schedule_rounded, ZHomeColors.of(context).tile, ZHomeColors.of(context).icon),
      BookingStatus.confirmed || BookingStatus.assigned || BookingStatus.accepted || BookingStatus.enRoute || BookingStatus.arrived => (
        Icons.person_outline_rounded,
        ZHomeColors.of(context).tile,
        ZHomeColors.of(context).icon
      ),
      null => (Icons.notifications_none, ZHomeColors.of(context).tile, ZHomeColors.of(context).hint),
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
    final c = ZHomeColors.of(context);
    final center = ShellScope.of(context).notifications;
    final registry = VerticalScope.of(context);
    final notices = [for (final m in registry.modules) ...m.notices(s)];
    return Scaffold(
      backgroundColor: c.page,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(builder: (context, box) {
          return ZHomeScale(
            unit: ZHomeScale.unitFor(box.maxWidth),
            child: Builder(builder: (context) {
              final u = context.hpx;
              return Column(
                children: [
                  ZCheckoutHeader(title: s['notifications'], backLabel: s['detailsBack'], onBack: () => Navigator.of(context).maybePop()),
                  Expanded(
                    child: ListenableBuilder(
                      listenable: center,
                      builder: (context, _) {
                        if (center.loadFailed && center.items.isEmpty && notices.isEmpty) { // a failed re-read keeps the list
                          return ListView(
                            key: const Key('notifications'),
                            padding: EdgeInsets.fromLTRB(u(37), u(16), u(37), u(48)),
                            children: [
                              StateMessage(
                                key: const Key('notifications-failed'),
                                icon: Icons.cloud_off_outlined,
                                title: s['notificationsFailed'],
                                actionLabel: s['retry'],
                                onAction: center.load,
                              ),
                            ],
                          );
                        }
                        if (center.items.isEmpty && notices.isEmpty && !center.loading) {
                          return ListView(
                            key: const Key('notifications'),
                            padding: EdgeInsets.fromLTRB(u(37), u(16), u(37), u(48)),
                            children: [
                              StateMessage(key: const Key('notifications-empty'), icon: Icons.notifications_none, title: s['notificationsEmptyTitle'], body: s['notificationsEmptyBody']),
                            ],
                          );
                        }
                        final children = <Widget>[];
                        String? lastGroup;
                        final entries = <(DateTime, Widget Function())>[
                          for (final n in center.items) (n.at, () => _row(n)),
                          for (final n in notices) (n.at, () => _noticeRow(n)),
                        ];
                        // Server order (newest first) holds until another direction has something to interleave.
                        if (notices.isNotEmpty) entries.sort((a, b) => b.$1.compareTo(a.$1));
                        for (final (at, row) in entries) {
                          final group = _groupLabel(s, at);
                          if (group != lastGroup) {
                            lastGroup = group;
                            children
                              ..add(SizedBox(height: u(8)))
                              ..add(Padding(
                                padding: EdgeInsets.fromLTRB(u(37), u(14), u(37), u(12)),
                                child: Text(group, style: zHomeText(size: u(30), weight: FontWeight.w800, color: c.ink)),
                              ));
                          }
                          children.add(Padding(padding: EdgeInsets.symmetric(horizontal: u(37)), child: row()));
                          children.add(SizedBox(height: u(14)));
                        }
                        return ListView(key: const Key('notifications'), padding: EdgeInsets.fromLTRB(0, u(8), 0, u(48)), children: children);
                      },
                    ),
                  ),
                ],
              );
            }),
          );
        }),
      ),
    );
  }

  static const _paymentActions = {
    'payment_claimed', 'payment_confirmed', 'payment_rejected', 'payment_return_requested', 'payment_return_sent', 'payment_return_rejected',
  };

  String _body(AppNotification n, Strings s) {
    final number = n.orderNumber?.trim();
    if (n.action == 'reschedule' && n.detail != null) {
      final dt = CityTime.tryParse(n.detail);
      if (dt != null) {
        final date = formatDayShort(s.lang, dt);
        final time = formatTime(dt);
        final result = s['notificationRescheduled'].replaceAll('{n}', number == null || number.isEmpty ? n.bookingId : number).replaceAll('{date}', date).replaceAll('{time}', time);
        return result;
      }
    }
    final bodyStatus = _paymentActions.contains(n.action)
        ? s['orEv_${n.action}']
        : n.status == null
            ? s['notificationGeneric']
            : statusLabel(s, n.status!);
    if (number != null && number.isNotEmpty) return '${s['order']}: $number · $bodyStatus';
    return bodyStatus;
  }

  Widget _noticeRow(VerticalNotice n) => NoticeRow(notice: n, unread: _unreadNotices.contains(n.id) || !n.read);

  Widget _row(AppNotification n) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final s = Strings.of(context);
    final (icon, bg, fg) = _medallion(n);
    final unread = _unreadAtOpen.contains(n.id) || !n.read; // also what arrived while open
    return Container(
      key: Key('notification-${n.id}'),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(u(22)),
        border: Border.all(color: c.cardBorder.withValues(alpha: 0.55)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(u(22)),
        onTap: () => _open(n),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: u(22), vertical: u(20)),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: u(80),
                height: u(80),
                decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
                child: Icon(icon, size: u(44), color: fg),
              ),
              SizedBox(width: u(20)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(n.serviceTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(31), weight: FontWeight.w800, color: c.ink, height: 1.2)),
                    SizedBox(height: u(4)),
                    Text(
                      _body(n, s),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: zHomeText(size: u(27), color: c.hint, height: 1.25),
                    ),
                  ],
                ),
              ),
              SizedBox(width: u(16)),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(formatTime(n.at), style: zHomeText(size: u(26), color: c.hint)),
                  if (unread) ...[
                    SizedBox(height: u(12)),
                    Container(width: u(18), height: u(18), decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle)),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
