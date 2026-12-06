import 'package:material_ui/material_ui.dart';

import '../disputes/disputes_api.dart';
import '../partners/partners_api.dart';
import '../ui/onboarding_screen.dart';
import '../ui/queue_screen.dart';
import '../ui/strings.dart';
import 'app_settings.dart';
import 'profile_screen.dart';

/// Signed-in shell: Обращения / Партнёры / Профиль. Only the selected tab is built, so each switch reloads from the server.
class ControlShell extends StatefulWidget {
  const ControlShell({super.key, required this.api, required this.partners, required this.settings, required this.onSignOut});
  final DisputesApi api;
  final PartnersApi partners;
  final AppSettings settings;
  final VoidCallback onSignOut;

  @override
  State<ControlShell> createState() => _ControlShellState();
}

class _ControlShellState extends State<ControlShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      body: switch (_tab) {
        0 => QueueScreen(key: const Key('tab-body-queue'), api: widget.api),
        1 => OnboardingScreen(key: const Key('tab-body-partners'), api: widget.partners),
        _ => ProfileScreen(settings: widget.settings, onSignOut: widget.onSignOut),
      },
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          NavigationDestination(key: const Key('tab-queue'), icon: const Icon(Icons.flag_outlined), selectedIcon: const Icon(Icons.flag), label: s['tabQueue']),
          NavigationDestination(key: const Key('tab-partners'), icon: const Icon(Icons.business_outlined), selectedIcon: const Icon(Icons.business), label: s['tabPartners']),
          NavigationDestination(key: const Key('tab-profile'), icon: const Icon(Icons.person_outline), selectedIcon: const Icon(Icons.person), label: s['tabProfile']),
        ],
      ),
    );
  }
}
