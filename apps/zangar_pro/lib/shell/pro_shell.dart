import '../ui/notifications_screen.dart';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../beauty/domain_switch.dart';
import '../jobs/jobs_api.dart';
import '../ui/dashboard_screen.dart';
import '../ui/pro_v31.dart';
import '../ui/income_screen.dart';
import '../ui/jobs_screen.dart';

import 'package:zangar_design/zangar_design.dart';

import '../ui/restricted_state.dart';
import '../ui/schedule_screen.dart';
import '../ui/strings.dart';
import '../ui/schedule_format.dart' show formatWeekdayName;
import 'app_settings.dart';
import 'profile_screen.dart';

/// Signed-in shell (Design V2): Главная / Заказы / Календарь / Доход / Профиль.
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
  /// Header titles by tab; Home shows the brand instead.
  static const _titles = ['tabHome', 'tabOrders', 'tabCalendar', 'incomeTitle', 'tabProfile'];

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
        key: _dashEpoch == 0 ? const Key('tab-body-home') : Key('tab-body-home-$_dashEpoch'),
        api: widget.api,
        openJobs: () => _select(1),
        onSignOut: widget.onSignOut,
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
      3 => IncomeScreen(key: const Key('tab-body-income'), api: widget.api),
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
            onSignOut: widget.onSignOut,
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
                  // The V3.1 «today header»: a 56 px title row with the date, 20 px from the edge.
                  toolbarHeight: _tab == 0 ? 56 : 66,
                  titleSpacing: _tab == 0 ? 20 : 16,
                  title: _tab == 0 ? const _HomeBrand() : Text(s[_titles[_tab]], maxLines: 1, overflow: TextOverflow.ellipsis),
                  actions: [
                    ProV31(
                      child: ZV31IconButton(
                        key: const Key('open-notifications'),
                        glyph: ZV31Glyph.bell,
                        label: s['notificationsTitle'],
                        badge: _unread > 0,
                        onPressed: _openNotifications,
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                ),
          // Empty unless the account also has the Beauty domain. «Сегодня» has its own chip instead (V3.1).
          body: Column(
            children: [
              if (!_accountPage && _tab != 0) const ProDomainSwitch(),
              Expanded(child: body),
            ],
          ),
          bottomNavigationBar: _accountPage ? const _DomainFooter() : _nav(s),
        ),
      ),
    );
  }

  Widget _nav(Strings s) {
    final items = [
      ('tab-home', Icons.home_outlined, Icons.home_rounded, 'tabHome'),
      ('tab-orders', Icons.assignment_outlined, Icons.assignment, 'tabOrders'),
      ('tab-schedule', Icons.calendar_month_outlined, Icons.calendar_month, 'tabCalendar'),
      ('tab-income', Icons.account_balance_wallet_outlined, Icons.account_balance_wallet, 'tabIncome'),
      ('tab-profile', Icons.person_outline, Icons.person, 'tabProfile'),
    ];
    return ZHomeNavBar(
      index: _tab,
      onSelected: _select,
      items: [
        for (final (key, icon, active, label) in items)
          ZHomeNavItem(key: Key(key), icon: icon, activeIcon: active, label: s[label]),
      ],
    );
  }
}

/// The domain switch under the full-screen account pages, which have no header or tab bar; empty for one domain.
class _DomainFooter extends StatelessWidget {
  const _DomainFooter();

  @override
  Widget build(BuildContext context) => const SafeArea(top: false, child: ProDomainSwitch());
}

/// «ZANGAR Pro» and today's date over the home tab.
class _HomeBrand extends StatelessWidget {
  const _HomeBrand();

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final s = Strings.of(context);
    final now = CityTime.now();
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            label: 'ZANGAR PRO',
            child: ExcludeSemantics(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'ZANGAR',
                    style: TextStyle(
                      fontFamily: zV31FontFamily,
                      color: z.ink,
                      fontWeight: FontWeight.w800,
                      fontSize: 20,
                      height: 1.2,
                      letterSpacing: .4,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                    decoration: BoxDecoration(color: z.primary, borderRadius: BorderRadius.circular(999)),
                    child: Text('PRO', style: TextStyle(color: z.onPrimary, fontWeight: FontWeight.w800, fontSize: 12)),
                  ),
                ],
              ),
            ),
          ),
          Text(
            '${formatWeekdayName(s.lang, now.weekday)}, ${formatDayLong(s.lang, now)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: ZV31Text.micro.copyWith(fontWeight: FontWeight.w500, height: 1.25, color: z.muted),
          ),
        ],
      ),
    );
  }
}
