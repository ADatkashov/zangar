import '../ui/notifications_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../beauty/domain_switch.dart';
import '../jobs/jobs_api.dart';
import '../ui/dashboard_screen.dart';
import '../ui/pro_chrome.dart';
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
  String _scheduleMode = 'day';

  /// Ref 8: a restricted account replaces the whole shell (no tab bar) until a retry
  /// re-reads /pro/me and the restriction is gone (ADR-011).
  bool _restricted = false;

  /// Waiting-for-link / deactivated account pages (refs 5, 9) are full screen too: no app bar, no tab bar.
  bool _accountPage = false;
  int _dashEpoch = 0;
  final _jobsMemory = JobsViewMemory();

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
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ProNotificationsScreen(
          load: widget.api.notifications,
          api: widget.api,
          markRead: () async {
              await widget.api.markNotificationsRead();
              if (mounted) setState(() => _unread = 0);
            },
        ),
      ),
    );
    if (mounted) _refreshUnread();
  }

  void _select(int i, {String scheduleMode = 'day'}) {
    setState(() {
      _tab = i;
      _scheduleMode = scheduleMode;
    });
    _refreshUnread();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final body = switch (_tab) {
      0 => DashboardScreen(
        key: _dashEpoch == 0
            ? const Key('tab-body-home')
            : Key('tab-body-home-$_dashEpoch'),
        api: widget.api,
        openJobs: () => _select(1),
        autoRefreshInterval: widget.autoRefreshInterval,
        onFullScreenChanged: (value) {
          if (mounted && _accountPage != value) setState(() => _accountPage = value);
        },
        onRestrictedChanged: (value) {
          if (mounted && _restricted != value) {
            setState(() => _restricted = value);
          }
        },
      ),
      1 => JobsScreen(
        key: const Key('tab-body-orders'),
        api: widget.api,
        memory: _jobsMemory,
        autoRefreshInterval: widget.autoRefreshInterval,
      ),
      // PageStorageKey ancestors let the scrollables restore their offset after a trip to another tab.
      2 => KeyedSubtree(
        key: const PageStorageKey<String>('tab-schedule-scroll'),
        child: ScheduleScreen(key: const Key('tab-body-schedule'), api: widget.api, initialMode: _scheduleMode),
      ),
      _ => KeyedSubtree(
        key: const PageStorageKey<String>('tab-profile-scroll'),
        child: ProfileScreen(
          key: const Key('tab-body-profile'),
          settings: widget.settings,
          onSignOut: widget.onSignOut,
          api: widget.api,
          onOpenSchedule: (mode) => _select(2, scheduleMode: mode),
        ),
      ),
    };
    // Android back / iOS swipe: a tab other than Home returns to Home first; only Home (the root) lets the
    // system leave the app. Pushed screens sit above the shell and pop before this is consulted.
    Widget root(Widget child) => PopScope<Object?>(
      canPop: _restricted || _tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _select(0);
      },
      child: child,
    );
    if (_restricted) {
      return root(
        Scaffold(
          bottomNavigationBar: const _DomainFooter(),
          body: RestrictedState(
            api: widget.api,
            onRetry: () => setState(() {
              _restricted = false;
              _dashEpoch++;
            }),
          ),
        ),
      );
    }
    return RealtimeRefresh(
      // The bell's dot follows the feed wherever the specialist is.
      topics: const {
        RealtimeTopics.order,
        RealtimeTopics.payment,
        RealtimeTopics.review,
        RealtimeTopics.chat,
        RealtimeTopics.notification,
      },
      onRefresh: _refreshUnread,
      child: root(
        Scaffold(
          appBar: _accountPage
              ? null
              : AppBar(
            // Reference 10 header: four-square brand mark + ZANGAR + PRO pill, bell with a red dot.
            toolbarHeight: 58,
            titleSpacing: 16,
            title: const ProBrandRow(),
            actions: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  IconButton(
                    key: const Key('open-notifications'),
                    tooltip: s['notificationsTitle'],
                    onPressed: _openNotifications,
                    iconSize: 30,
                    icon: const Icon(Icons.notifications_none_outlined),
                  ),
                  if (_unread > 0)
                    const Positioned(
                      top: 8,
                      right: 9,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: ProPalette.badgeRed,
                          shape: BoxShape.circle,
                        ),
                        child: SizedBox(width: 11, height: 11),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 8),
            ],
          ),
          // Empty unless the account also has the Beauty domain.
          body: Column(children: [if (!_accountPage) const ProDomainSwitch(), Expanded(child: body)]),
          bottomNavigationBar: _accountPage ? const _DomainFooter() : ProBottomNav(
            selected: _tab,
            onSelected: _select,
            items: [
              ProNavItem(
                itemKey: const Key('tab-home'),
                icon: Icons.home_outlined,
                selectedIcon: Icons.home_rounded,
                label: s['tabHome'],
              ),
              ProNavItem(
                itemKey: const Key('tab-orders'),
                icon: Icons.assignment_outlined,
                selectedIcon: Icons.assignment,
                label: s['tabOrders'],
              ),
              ProNavItem(
                itemKey: const Key('tab-schedule'),
                icon: Icons.calendar_month_outlined,
                selectedIcon: Icons.calendar_month,
                label: s['tabSchedule'],
              ),
              ProNavItem(
                itemKey: const Key('tab-profile'),
                icon: Icons.person_outline,
                selectedIcon: Icons.person,
                label: s['tabProfile'],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The domain switch under the full-screen account pages, which have no header or tab bar; empty for one domain.
class _DomainFooter extends StatelessWidget {
  const _DomainFooter();

  @override
  Widget build(BuildContext context) => const SafeArea(top: false, child: ProDomainSwitch());
}
