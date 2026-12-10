import '../applications/applications_api.dart';
import 'package:material_ui/material_ui.dart';

import '../catalog/catalog_api.dart';
import '../disputes/disputes_api.dart';
import '../orders/orders_api.dart';
import '../partners/partners_api.dart';
import '../support/support_api.dart';
import '../ui/support_queue_screen.dart';
import '../ui/directory_screen.dart';
import '../ui/orders_screen.dart';
import '../ui/queue_screen.dart';
import '../ui/strings.dart';
import 'app_settings.dart';
import 'overview_screen.dart';
import 'profile_screen.dart';

/// Desktop rail and compact navigation share the same server-backed sections.
enum _Section { overview, queue, orders, support, partners, profile }

class ControlShell extends StatefulWidget {
  const ControlShell({
    super.key,
    required this.api,
    required this.partners,
    required this.support,
    this.orders,
    this.catalog,
    this.applications,
    required this.settings,
    required this.onSignOut,
  });
  final DisputesApi api;
  final PartnersApi partners;
  final SupportApi support;

  /// Order list and history; the section is shown only when the app provides it.
  final ControlOrdersApi? orders;

  /// Services, categories and clients; shown inside the directory when the app provides it.
  final CatalogApi? catalog;
  final ApplicationsApi? applications;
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
    final sections = [for (final x in _Section.values) if (x != _Section.orders || widget.orders != null) x];
    final all = {
      _Section.overview: (
        'tab-overview',
        s['tabOverview'],
        Icons.dashboard_outlined,
        Icons.dashboard,
      ),
      _Section.queue: ('tab-queue', s['tabQueue'], Icons.flag_outlined, Icons.flag),
      _Section.orders: ('tab-orders', s['tabOrders'], Icons.receipt_long_outlined, Icons.receipt_long),
      _Section.support: (
        'tab-support',
        s['tabSupport'],
        Icons.support_agent_outlined,
        Icons.support_agent,
      ),
      _Section.partners: (
        'tab-partners',
        s['tabPartners'],
        Icons.business_outlined,
        Icons.business,
      ),
      _Section.profile: ('tab-profile', s['tabProfile'], Icons.person_outline, Icons.person),
    };
    final destinations = [for (final x in sections) all[x]!];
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
      _Section.orders => OrdersScreen(key: const Key('tab-body-orders'), api: widget.orders!),
      _Section.support => SupportQueueScreen(
        key: const Key('tab-body-support'),
        api: widget.support,
      ),
      _Section.partners => DirectoryScreen(partners: widget.partners, catalog: widget.catalog, applications: widget.applications),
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
                    selectedIndex: sections.indexOf(_section),
                    onDestinationSelected: (index) =>
                        _select(sections[index]),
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
            selectedIndex: sections.indexOf(_section),
            labelBehavior:
                bounds.maxWidth < 380 ||
                    MediaQuery.textScalerOf(context).scale(16) > 20
                ? NavigationDestinationLabelBehavior.onlyShowSelected
                : NavigationDestinationLabelBehavior.alwaysShow,
            onDestinationSelected: (index) => _select(sections[index]),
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
