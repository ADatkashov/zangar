import 'package:material_ui/material_ui.dart';

import '../disputes/disputes_api.dart';
import '../partners/partners_api.dart';
import '../support/support_api.dart';
import '../ui/support_queue_screen.dart';
import '../ui/onboarding_screen.dart';
import '../ui/queue_screen.dart';
import '../ui/strings.dart';
import 'app_settings.dart';
import 'overview_screen.dart';
import 'profile_screen.dart';

/// Desktop rail and compact navigation share the same server-backed sections.
enum _Section { overview, queue, support, partners, profile }

class ControlShell extends StatefulWidget {
  const ControlShell({
    super.key,
    required this.api,
    required this.partners,
    required this.support,
    required this.settings,
    required this.onSignOut,
  });
  final DisputesApi api;
  final PartnersApi partners;
  final SupportApi support;
  final AppSettings settings;
  final VoidCallback onSignOut;

  @override
  State<ControlShell> createState() => _ControlShellState();
}

class _ControlShellState extends State<ControlShell> {
  _Section _section = _Section.overview;

  void _select(_Section section) => setState(() => _section = section);

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final destinations = [
      (
        'tab-overview',
        s['tabOverview'],
        Icons.dashboard_outlined,
        Icons.dashboard,
      ),
      ('tab-queue', s['tabQueue'], Icons.flag_outlined, Icons.flag),
      (
        'tab-support',
        s['tabSupport'],
        Icons.support_agent_outlined,
        Icons.support_agent,
      ),
      (
        'tab-partners',
        s['tabPartners'],
        Icons.business_outlined,
        Icons.business,
      ),
      ('tab-profile', s['tabProfile'], Icons.person_outline, Icons.person),
    ];
    final body = switch (_section) {
      _Section.overview => OverviewScreen(
        disputes: widget.api,
        support: widget.support,
        onDisputes: () => _select(_Section.queue),
        onSupport: () => _select(_Section.support),
      ),
      _Section.queue => QueueScreen(
        key: const Key('tab-body-queue'),
        api: widget.api,
      ),
      _Section.support => SupportQueueScreen(
        key: const Key('tab-body-support'),
        api: widget.support,
      ),
      _Section.partners => OnboardingScreen(
        key: const Key('tab-body-partners'),
        api: widget.partners,
      ),
      _Section.profile => ProfileScreen(
        settings: widget.settings,
        onSignOut: widget.onSignOut,
      ),
    };

    return LayoutBuilder(
      builder: (context, bounds) {
        if (bounds.maxWidth >= 960 &&
            MediaQuery.textScalerOf(context).scale(16) <= 20) {
          return Scaffold(
            body: SafeArea(
              child: Row(
                children: [
                  NavigationRail(
                    extended: true,
                  scrollable: true,
                    minExtendedWidth: 200,
                    leading: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        s['appName'],
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    selectedIndex: _section.index,
                    onDestinationSelected: (index) =>
                        _select(_Section.values[index]),
                    destinations: [
                      for (final (key, label, icon, selectedIcon)
                          in destinations)
                        NavigationRailDestination(
                          icon: Icon(icon, key: Key(key)),
                          selectedIcon: Icon(selectedIcon, key: Key(key)),
                          label: Text(label),
                        ),
                    ],
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(child: body),
                ],
              ),
            ),
          );
        }
        return Scaffold(
          body: body,
          bottomNavigationBar: NavigationBar(
            selectedIndex: _section.index,
            labelBehavior:
                bounds.maxWidth < 380 ||
                    MediaQuery.textScalerOf(context).scale(16) > 20
                ? NavigationDestinationLabelBehavior.onlyShowSelected
                : NavigationDestinationLabelBehavior.alwaysShow,
            onDestinationSelected: (index) => _select(_Section.values[index]),
            destinations: [
              for (final (key, label, icon, selectedIcon) in destinations)
                NavigationDestination(
                  key: Key(key),
                  icon: Icon(icon),
                  selectedIcon: Icon(selectedIcon),
                  label: label,
                ),
            ],
          ),
        );
      },
    );
  }
}
