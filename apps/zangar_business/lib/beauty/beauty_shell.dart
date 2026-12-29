import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';

import '../shell/app_settings.dart';
import '../ui/biz_chrome.dart';
import 'beauty_strings.dart';
import 'bookings_tab.dart';
import 'finance_tab.dart';
import 'home_tab.dart';
import 'more_tab.dart';
import 'team_tab.dart';

/// The salon cabinet: the Beauty workspace of ZANGAR Business.
class BeautyShell extends StatefulWidget {
  const BeautyShell({super.key, required this.api, required this.settings, required this.onSignOut});
  final BeautyApi api;
  final AppSettings settings;
  final VoidCallback onSignOut;

  @override
  State<BeautyShell> createState() => _BeautyShellState();
}

class _BeautyShellState extends State<BeautyShell> {
  int _tab = 0;

  void _select(int tab) => setState(() => _tab = tab);

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _select(0);
      },
      child: Scaffold(
        body: switch (_tab) {
          0 => BeautyHomeTab(api: widget.api, openBookings: () => _select(1)),
          1 => BookingsTab(api: widget.api),
          2 => TeamTab(api: widget.api),
          3 => FinanceTab(api: widget.api),
          _ => MoreTab(api: widget.api, settings: widget.settings, onSignOut: widget.onSignOut),
        },
        bottomNavigationBar: BizNavFrame(
          child: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: _select,
            destinations: [
              NavigationDestination(key: const Key('beauty-tab-home'), icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home_rounded), label: s['navHome']),
              NavigationDestination(key: const Key('beauty-tab-bookings'), icon: const Icon(Icons.calendar_today_outlined), selectedIcon: const Icon(Icons.calendar_today), label: s['navBookings']),
              NavigationDestination(key: const Key('beauty-tab-team'), icon: const Icon(Icons.groups_outlined), selectedIcon: const Icon(Icons.groups), label: s['navTeam']),
              NavigationDestination(key: const Key('beauty-tab-finance'), icon: const Icon(Icons.account_balance_wallet_outlined), selectedIcon: const Icon(Icons.account_balance_wallet), label: s['navFinance']),
              NavigationDestination(key: const Key('beauty-tab-more'), icon: const Icon(Icons.more_horiz), label: s['navMore']),
            ],
          ),
        ),
      ),
    );
  }
}
