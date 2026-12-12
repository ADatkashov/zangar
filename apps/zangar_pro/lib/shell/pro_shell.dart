import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../ui/dashboard_screen.dart';
import '../ui/jobs_screen.dart';
import '../ui/schedule_screen.dart';
import '../ui/strings.dart';
import 'app_settings.dart';
import 'profile_screen.dart';

/// Signed-in shell: Главная / Заказы / Расписание / Профиль (exactly four tabs).
/// Notifications live behind the bell in the header. Only the selected tab is built, so every
/// switch reloads from the server (a job finished in "Заказы" must show up everywhere fresh).
class ProShell extends StatefulWidget {
  const ProShell({
    super.key,
    required this.api,
    required this.settings,
    required this.onSignOut,
  });
  final JobsApi api;
  final AppSettings settings;
  final VoidCallback onSignOut;

  @override
  State<ProShell> createState() => _ProShellState();
}

class _ProShellState extends State<ProShell> {
  int _tab = 0;
  int _unread = 0;

  @override
  void initState() {
    super.initState();
    _refreshUnread();
  }

  Future<void> _refreshUnread() async {
    try {
      final feed = await widget.api.notifications();
      if (mounted) setState(() => _unread = feed.unread);
    } catch (_) {
      // the badge is informational; the notifications screen shows the honest error itself
    }
  }

  Future<void> _openNotifications() async {
    final s = Strings.of(context);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(s['notificationsTitle'])),
          body: NotificationsView(
            load: widget.api.notifications,
            markRead: () async {
              await widget.api.markNotificationsRead();
              if (mounted) setState(() => _unread = 0);
            },
            title: s['notificationsTitle'],
            describe: (n) => describeFeedItem(n, (k) => s[k]),
            formatWhen: (t) => formatWhen(s.lang, t),
            emptyTitle: s['notificationsEmptyTitle'],
            emptyBody: s['notificationsEmptyBody'],
            failedText: s['notificationsFailed'],
            retryLabel: s['retry'],
          ),
        ),
      ),
    );
    if (mounted) _refreshUnread();
  }

  void _select(int i) {
    setState(() => _tab = i);
    _refreshUnread();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final body = switch (_tab) {
      0 => DashboardScreen(key: const Key('tab-body-home'), api: widget.api),
      1 => JobsScreen(key: const Key('tab-body-orders'), api: widget.api),
      2 => ScheduleScreen(key: const Key('tab-body-schedule'), api: widget.api),
      _ => ProfileScreen(
        key: const Key('tab-body-profile'),
        settings: widget.settings,
        onSignOut: widget.onSignOut,
        api: widget.api,
      ),
    };
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const ZangarSparkleMark(size: 28),
            const SizedBox(width: ZSpace.sm),
            Expanded(
              child: Text(
                s['appName'],
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            key: const Key('open-notifications'),
            tooltip: s['notificationsTitle'],
            onPressed: _openNotifications,
            icon: Badge(
              isLabelVisible: _unread > 0,
              label: Text('$_unread'),
              child: const Icon(Icons.notifications_none_outlined),
            ),
          ),
        ],
      ),
      body: body,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: _select,
        destinations: [
          NavigationDestination(
            key: const Key('tab-home'),
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home),
            label: s['tabHome'],
          ),
          NavigationDestination(
            key: const Key('tab-orders'),
            icon: const Icon(Icons.assignment_outlined),
            selectedIcon: const Icon(Icons.assignment),
            label: s['tabOrders'],
          ),
          NavigationDestination(
            key: const Key('tab-schedule'),
            icon: const Icon(Icons.calendar_month_outlined),
            selectedIcon: const Icon(Icons.calendar_month),
            label: s['tabSchedule'],
          ),
          NavigationDestination(
            key: const Key('tab-profile'),
            icon: const Icon(Icons.person_outline),
            selectedIcon: const Icon(Icons.person),
            label: s['tabProfile'],
          ),
        ],
      ),
    );
  }
}
