import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../shell/app_settings.dart';
import 'bookings_tab.dart';
import 'calendar_tab.dart';
import 'domain_switch.dart';
import 'home_tab.dart';
import 'income_tab.dart';
import 'notifications_screen.dart';
import 'profile_tab.dart';
import 'strings.dart';
import 'v2.dart';
import 'kit.dart';
import 'workspaces.dart';

/// The Beauty workspace of ZANGAR Pro (Design V2): Главная / Записи / Календарь / Доход / Профиль, with the header,
/// the bell and the domain switch above every tab.
class BeautyProShell extends StatefulWidget {
  const BeautyProShell({
    super.key,
    required this.beauty,
    required this.settings,
    required this.onSignOut,
    this.autoRefreshInterval,
  });
  final BeautyWorkspace beauty;
  final AppSettings settings;
  final VoidCallback onSignOut;

  /// Silent reload cadence (set by the app; null in tests). There is no realtime channel for Beauty.
  final Duration? autoRefreshInterval;

  @override
  State<BeautyProShell> createState() => _BeautyProShellState();
}

class _BeautyProShellState extends State<BeautyProShell> with WidgetsBindingObserver {
  int _tab = 0;
  int _unread = 0;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.beauty.changes.addListener(_refreshUnread);
    final every = widget.autoRefreshInterval;
    if (every != null) _poll = Timer.periodic(every, (_) => widget.beauty.changes.bump());
    _refreshUnread();
  }

  @override
  void dispose() {
    _poll?.cancel();
    widget.beauty.changes.removeListener(_refreshUnread);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) widget.beauty.changes.bump();
  }

  Future<void> _refreshUnread() async {
    try {
      final feed = await widget.beauty.api.notifications();
      if (mounted) setState(() => _unread = feed.unread);
    } on Object {
      // The badge is informational; the notifications screen shows its own error.
    }
  }

  void _select(int tab) => setState(() => _tab = tab);

  Future<void> _openNotifications() async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => BeautyNotificationsScreen(beauty: widget.beauty)));
    widget.beauty.changes.bump();
  }

  Widget _body() => switch (_tab) {
    0 => BeautyHomeTab(
      key: const Key('beauty-body-home'),
      beauty: widget.beauty,
      openTab: _select,
      unread: _unread,
      openNotifications: _openNotifications,
    ),
    1 => BeautyBookingsTab(key: const Key('beauty-body-bookings'), beauty: widget.beauty),
    2 => BeautyCalendarTab(key: const Key('beauty-body-calendar'), beauty: widget.beauty),
    3 => BeautyIncomeTab(key: const Key('beauty-body-income'), beauty: widget.beauty),
    _ => BeautyProfileTab(
      key: const Key('beauty-body-profile'),
      beauty: widget.beauty,
      settings: widget.settings,
      onSignOut: widget.onSignOut,
      openIncome: () => _select(3),
    ),
  };

  @override
  Widget build(BuildContext context) => BeautyTheme(
    child: PopScope<Object?>(
      canPop: _tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _select(0);
      },
      child: BeautySignOutScope(onSignOut: widget.onSignOut, child: Builder(builder: _scaffold)),
    ),
  );

  Widget _scaffold(BuildContext context) {
    final s = BeautyStrings.of(context);
    final titles = ['', s['bookings'], s['calendar'], s['income'], s['profile']];
    final items = [
      ('beauty-tab-home', Icons.home_outlined, Icons.home_outlined, s['tabHome']),
      ('beauty-tab-bookings', Icons.assignment_outlined, Icons.assignment_outlined, s['tabBookings']),
      ('beauty-tab-calendar', Icons.calendar_today_outlined, Icons.calendar_today_outlined, s['tabCalendar']),
      (
        'beauty-tab-income',
        Icons.account_balance_wallet_outlined,
        Icons.account_balance_wallet_outlined,
        s['tabIncome'],
      ),
      ('beauty-tab-profile', Icons.person_outline, Icons.person_outline, s['tabProfile']),
    ];
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      // «Сегодня» is V3.1 and draws its own header (frame 127:204093).
      backgroundColor: _tab == 0 ? (dark ? ZV31.workDark : ZV31.workLight).bg : null,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            if (_tab != 0) ...[
              _Header(title: titles[_tab], unread: _unread, onBell: _openNotifications),
              const ProDomainSwitch(),
            ],
            Expanded(child: _body()),
          ],
        ),
      ),
      bottomNavigationBar: ZHomeNavBar(
        index: _tab,
        onSelected: _select,
        items: [
          for (final (key, icon, active, label) in items)
            ZHomeNavItem(key: Key(key), icon: icon, activeIcon: active, label: label),
        ],
      ),
    );
  }
}

/// The title of a tab and the bell.
class _Header extends StatelessWidget {
  const _Header({required this.title, required this.unread, required this.onBell});
  final String title;
  final int unread;
  final VoidCallback onBell;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(17, 10, 17, 10),
      child: Row(
        children: [
          Expanded(child: V2Heading(title, size: 23)),
          V2IconButton(
            key: const Key('beauty-bell'),
            icon: Icons.notifications_none_outlined,
            label: s['notifications'],
            dot: unread > 0,
            onPressed: onBell,
          ),
        ],
      ),
    );
  }
}
