import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../ui/dashboard_screen.dart';
import '../ui/jobs_screen.dart';
import '../ui/restricted_state.dart';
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
    this.autoRefreshInterval,
  });
  final JobsApi api;
  final AppSettings settings;
  final VoidCallback onSignOut;

  /// Silent reload cadence for dashboard/jobs (set by the app entrypoint; null in tests).
  final Duration? autoRefreshInterval;

  @override
  State<ProShell> createState() => _ProShellState();
}

class _ProShellState extends State<ProShell> {
  int _tab = 0;
  int _unread = 0;

  /// Ref 8: a restricted account replaces the whole shell (no tab bar) until a retry
  /// re-reads /pro/me and the restriction is gone (ADR-011).
  bool _restricted = false;
  int _dashEpoch = 0;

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
      0 => DashboardScreen(
        key: _dashEpoch == 0 ? const Key('tab-body-home') : Key('tab-body-home-$_dashEpoch'),
        api: widget.api,
        openJobs: () => _select(1),
        autoRefreshInterval: widget.autoRefreshInterval,
        onRestrictedChanged: (value) {
          if (mounted && _restricted != value) setState(() => _restricted = value);
        },
      ),
      1 => JobsScreen(key: const Key('tab-body-orders'), api: widget.api, autoRefreshInterval: widget.autoRefreshInterval),
      2 => ScheduleScreen(key: const Key('tab-body-schedule'), api: widget.api),
      _ => ProfileScreen(
        key: const Key('tab-body-profile'),
        settings: widget.settings,
        onSignOut: widget.onSignOut,
        api: widget.api,
        onOpenSchedule: () => _select(2),
      ),
    };
    if (_restricted) {
      return Scaffold(
        body: RestrictedState(
          api: widget.api,
          onRetry: () => setState(() {
            _restricted = false;
            _dashEpoch++;
          }),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        // Reference 10 header: emerald sparkle + ZANGAR + PRO pill, bell with a red dot.
        title: Row(
          children: [
            const ZangarSparkleMark(
              size: 28,
              colors: [Color(0xFF34D399), Color(0xFF059669), Color(0xFF047857)],
            ),
            const SizedBox(width: ZSpace.sm),
            Flexible(
              child: Text(
                'ZANGAR',
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(width: ZSpace.xs),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFF047857),
                borderRadius: BorderRadius.circular(999),
              ),
              child: const Text(
                'PRO',
                style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 0.6),
              ),
            ),
          ],
        ),
        actions: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              IconButton(
                key: const Key('open-notifications'),
                tooltip: s['notificationsTitle'],
                onPressed: _openNotifications,
                icon: const Icon(Icons.notifications_none_outlined),
              ),
              if (_unread > 0)
                const Positioned(
                  top: 8,
                  right: 8,
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: Color(0xFFFF4D4F), shape: BoxShape.circle),
                    child: SizedBox(width: 10, height: 10),
                  ),
                ),
            ],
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
