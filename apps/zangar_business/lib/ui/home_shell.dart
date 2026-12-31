import 'package:material_ui/material_ui.dart';

import '../onboarding/onboarding_api.dart';
import '../access/partner_access.dart';
import '../marketing/marketing_api.dart';
import '../orders/orders_api.dart';
import 'finance.dart';
import '../services/services_api.dart';
import '../shell/app_settings.dart';
import '../shell/company_edit_screen.dart';
import '../shell/company_profile.dart';
import '../shell/profile_screen.dart';
import 'biz_chrome.dart';
import 'calendar_screen.dart';
import 'disputes_screen.dart';
import 'marketing_screen.dart';
import 'notifications_screen.dart';
import 'overview_screen.dart';
import 'queue_screen.dart';
import 'reviews_screen.dart';
import 'services_screen.dart';
import 'strings.dart';
import 'team_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.api, required this.services, required this.onSignOut, this.settings, this.onboarding, this.autoRefreshInterval});
  final OrdersApi api;
  final ServicesApi services;
  final VoidCallback onSignOut;

  /// Read-only company hub source; null hides the hub (widget-test hosts).
  final OnboardingApi? onboarding;

  /// Theme/language owned by the app; in-memory when absent (tests).
  final AppSettings? settings;

  /// Silent reload cadence for the overview/queue tabs (set by the app entrypoint; null in tests).
  final Duration? autoRefreshInterval;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;
  late final AppSettings _settings = widget.settings ?? AppSettings();

  void _select(int tab) => setState(() => _tab = tab);

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    // Android Back / iOS swipe on a non-home tab returns to Home first; only Home may leave the app.
    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _select(0);
      },
      child: Scaffold(
      // Only the selected tab is built: every switch reloads from the server, so the queue and the team never show stale data.
      body: switch (_tab) {
        0 => OverviewScreen(
            api: widget.api,
            services: widget.services,
            openQueue: () => _select(1),
            openTeam: () => _select(3),
            openServices: _openServices,
            openProfile: () => _select(4),
            openNotifications: () => _openNotifications(s),
            companyLoader: widget.onboarding == null ? null : (lang) => loadCompanyProfile(widget.onboarding!, lang),
            autoRefreshInterval: widget.autoRefreshInterval,
          ),
        1 => QueueScreen(key: const Key('tab-body-queue'), api: widget.api, autoRefreshInterval: widget.autoRefreshInterval),
        2 => CalendarScreen(key: const Key('tab-body-calendar'), api: widget.api),
        3 => TeamScreen(key: const Key('tab-body-team'), api: widget.api, services: widget.services),
        _ => ProfileScreen(
            settings: _settings,
            onSignOut: widget.onSignOut,
            onOpenServices: _openServices,
            onOpenReviews: _openReviews,
            onOpenDisputes: _openDisputes,
            onOpenNotifications: () => _openNotifications(s),
            onOpenPayments: widget.api is HttpOrdersApi && PartnerAccessScope.of(context).canHandlePayments
                ? () => openCompanyPayments(context, widget.api as HttpOrdersApi)
                : null,
            onOpenMarketing: _openMarketing(PartnerAccessScope.of(context)),
            onEditCompany: widget.onboarding == null || !PartnerAccessScope.of(context).canEditProfile ? null : _openCompanyEdit,
            companyLoader: widget.onboarding == null ? null : (lang) => loadCompanyProfile(widget.onboarding!, lang),
            scheduleLoader: widget.api.schedule,
          ),
      },
      bottomNavigationBar: BizNavFrame(
        child: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: _select,
        destinations: [
          NavigationDestination(key: const Key('tab-overview'), icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home_rounded), label: s['v2Today']),
          NavigationDestination(key: const Key('tab-queue'), icon: const Icon(Icons.assignment_outlined), selectedIcon: const Icon(Icons.assignment), label: s['queue']),
          NavigationDestination(key: const Key('tab-calendar'), icon: const Icon(Icons.calendar_today_outlined), selectedIcon: const Icon(Icons.calendar_today), label: s['calendar']),
          NavigationDestination(key: const Key('tab-team'), icon: const Icon(Icons.groups_outlined), selectedIcon: const Icon(Icons.groups), label: s['team']),
          NavigationDestination(key: const Key('tab-profile'), icon: const Icon(Icons.person_outline), selectedIcon: const Icon(Icons.person), label: s['tabProfile']),
        ],
      ),
      ),
      ),
    );
  }

  Future<void> _openServices() => Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => ServicesScreen(key: const Key('tab-body-services'), api: widget.services)),
  );

  /// Figures need BOOKINGS_READ_ALL, codes FINANCE_READ: a role with neither gets no entry.
  VoidCallback? _openMarketing(PartnerPermissions permissions) {
    final marketing = marketingOf(widget.api);
    if (marketing == null || !(permissions.canReadAllBookings || permissions.canSeeFinance)) return null;
    return () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => MarketingScreen(api: marketing)));
  }

  Future<void> _openDisputes() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => DisputesScreen(api: widget.api)),
    );
  }

  Future<bool> _openCompanyEdit(CompanyProfile profile) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => CompanyEditScreen(api: widget.onboarding!, initial: profile)),
    );
    return changed ?? false;
  }

  Future<void> _openReviews() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ReviewsScreen(api: widget.api)),
    );
  }

  Future<void> _openNotifications(Strings s) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NotificationsScreen(key: const Key('tab-body-notifications'), api: widget.api),
      ),
    );
  }
}
