import 'package:material_ui/material_ui.dart';

import '../booking/scope.dart';
import '../ui/components.dart';
import '../ui/requests_tab.dart' show statusLabel;
import '../ui/status_screen.dart';
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatDay, formatTime;
import '../ui/theme.dart';
import 'notification_center.dart';
import 'scope.dart';

/// Status changes of the customer's own orders (from the server). Opening the screen marks them as read.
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
      await center.load();
      if (mounted) await center.markAllRead(); // the items keep their "new" look for this visit; the badge clears on the server
    });
  }

  Future<void> _open(AppNotification n) async {
    final api = BookingScope.of(context).api;
    final nav = Navigator.of(context);
    try {
      final request = await api.refresh(n.bookingId);
      await nav.push(MaterialPageRoute<void>(builder: (_) => StatusScreen(request: request)));
    } on Object {
      // the order cannot be opened right now; the list stays as it is
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final center = ShellScope.of(context).notifications;
    return Scaffold(
      appBar: AppBar(title: Text(s['notifications'])),
      body: ListenableBuilder(
        listenable: center,
        builder: (context, _) => ListView(
          key: const Key('notifications'),
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, ZSpace.xl),
          children: [
            if (center.loadFailed)
              StateMessage(
                key: const Key('notifications-failed'),
                icon: Icons.cloud_off_outlined,
                title: s['notificationsFailed'],
                actionLabel: s['retry'],
                onAction: center.load,
              )
            else if (center.items.isEmpty && !center.loading)
              StateMessage(key: const Key('notifications-empty'), icon: Icons.notifications_none, title: s['notificationsEmptyTitle'], body: s['notificationsEmptyBody']),
            for (final n in center.items)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ZCard(
                  key: Key('notification-${n.id}'),
                  onTap: () => _open(n),
                  child: Row(children: [
                    Icon(n.read ? Icons.notifications_none : Icons.notifications_active, color: n.read ? z.muted : z.primary),
                    const SizedBox(width: ZSpace.md),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(n.serviceTitle, style: Theme.of(context).textTheme.titleMedium),
                        Text(n.status == null ? s['notificationGeneric'] : statusLabel(s, n.status!)),
                        Text('${formatDay(s.lang, n.at)}, ${formatTime(n.at)}', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: z.muted)),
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
