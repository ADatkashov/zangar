import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import '../applications/applications_api.dart';
import '../catalog/catalog_api.dart';
import '../disputes/disputes_api.dart';
import '../home/home_api.dart';
import '../orders/orders_api.dart';
import '../partners/partners_api.dart';
import '../registry/shard_registry_api.dart';
import '../account/account_security_api.dart';
import '../marketing/banners_api.dart';
import '../reviews/reviews_api.dart';
import '../support/support_api.dart';
import 'section_stack.dart';
import 'section_back.dart';
import 'unsaved_guard.dart';
import '../ui/infrastructure/database_infrastructure_screen.dart';
import '../admin/access.dart';
import '../security_trust/trust_models.dart' show TrustPerm;
import '../ui/strings.dart';
import 'app_settings.dart';
import '../flags/flags_screen.dart';
import '../flags/platform_flags.dart';
import 'control_domain.dart';
import 'control_section.dart';
import 'control_sidebar.dart';
import 'control_backends.dart';
import '../notifications/control_notifications_api.dart';
import 'shell_layout.dart';
import 'header_brand.dart';
import 'home_services_backends.dart';
import 'home_services_router.dart';
import '../ui/control_palette.dart';

class ControlShell extends StatefulWidget implements HomeServicesBackends {
  const ControlShell({
    super.key,
    required this.api,
    required this.partners,
    required this.support,
    this.orders,
    this.catalog,
    this.applications,
    this.reviews,
    this.banners,
    this.accountSecurity,
    this.access,
    this.home,
    this.registry,
    required this.settings,
    required this.onSignOut,
    this.flags, this.domains = const [],
  });
  @override
  final DisputesApi api;
  @override
  final PartnersApi partners;
  @override
  final SupportApi support;

  /// Order list and history; the section is shown only when the app provides it.
  @override
  final ControlOrdersApi? orders;

  /// Services, categories and clients; shown inside the directory when the app provides it.
  @override
  final CatalogApi? catalog;
  @override
  final ApplicationsApi? applications;

  /// Reviews moderation queue; the section shows an honest blocked state when absent.
  @override
  final ReviewsApi? reviews;

  /// Home banners; the marketing section shows an honest blocked state when absent.
  @override
  final BannersApi? banners;

  /// Client Home management; the section shows an honest blocked state when absent.
  @override
  final HomeManagementApi? home;

  /// Read-only shard registry; the section exists only for an operator whose profile is loaded.
  final ShardRegistryApi? registry;

  /// Own-account sessions/credentials in settings; the card is skipped when absent.
  @override
  final AccountSecurityApi? accountSecurity;

  @override
  final ControlAccess? access; // `GET /control/me`: hides Administrators and the client card without permission
  @override
  final AppSettings settings;
  @override
  final VoidCallback onSignOut;

  /// Platform feature flags; null or unavailable hides the section.
  final PlatformFlags? flags;

  /// Other business directions; empty (or none available) keeps the console Home Services only.
  final List<ControlDomain> domains;

  @override
  State<ControlShell> createState() => _ControlShellState();
}

class _ControlShellState extends State<ControlShell> {
  final GlobalKey<ScaffoldState> _compactScaffoldKey =
      GlobalKey<ScaffoldState>();
  /// Navigator of each section's content area (wide layout); one key per direction and section so state is never shared.
  final Map<(ControlDomain?, ControlSection), GlobalKey<NavigatorState>> _nestedKeys = {};
  GlobalKey<NavigatorState> _nestedKey(ControlSection section) => _nestedKeys.putIfAbsent((_domain, section), GlobalKey<NavigatorState>.new);
  ControlSection _section = ControlSection.overview;
  ControlDomain? _domain; // null = Home Services
  bool _collapsed = false;
  int _disputesSegment = 0; // 0 = disputes, 1 = support
  final _homeDraft = SectionDraftGuard();

  /// Leaving an unsaved Home layout asks first: a section left for long is rebuilt and would lose the draft.
  Future<bool> _mayLeave(bool leaving) async {
    if (_domain != null || _section != ControlSection.homeScreen || !leaving || !_homeDraft.dirty) return true;
    if (await confirmDiscard(context) != true || !mounted) return false;
    _homeDraft.discard?.call();
    return true;
  }

  Future<void> _select(ControlSection section) async {
    if (!await _mayLeave(section != _section)) return;
    setState(() => _section = section);
  }

  Future<void> _selectDomain(ControlDomain? domain) async {
    if (domain == _domain || !await _mayLeave(true)) return;
    setState(() => _domain = domain);
  }

  Future<void> _onBack(bool didPop, Object? result) => handleSectionBack(
    didPop: didPop,
    scaffold: _compactScaffoldKey.currentState,
    nested: _nestedKey(_section).currentState,
    atHome: _section == _destinations.first,
    goHome: () {
      if (mounted) _select(_destinations.first);
    },
  );

  void _openDisputesSupport(int segment) => setState(() {
    _section = ControlSection.disputesSupport;
    _disputesSegment = segment;
  });

  /// Fails closed: hidden until an active operator's permissions are known. Whether this operator may read the
  /// registry is decided by the registry service itself; its refusal is shown on the screen.
  bool get _showInfrastructure => widget.registry != null && (widget.access?.can(Perm.ordersRead) ?? false);

  bool _isVisible(ControlSection section) => section == ControlSection.flags
      ? widget.flags?.available ?? false
      : section == ControlSection.infrastructure
      ? _showInfrastructure
      : _domain != null
      ? section == ControlSection.settings || _domain!.covers(section)
      : _permits(section) && section.isVisible(
          hasOrders: widget.orders != null,
          hasCatalog: widget.catalog != null,
          showAdmins: widget.access?.showAdmins ?? true,
          hasModeration: widget.applications != null || widget.reviews != null || ControlBackends.maybeOf(context)?.specialistRequests != null,
          hasAudit: widget.access?.admin != null && widget.access!.can(Perm.auditRead),
          hasNotifications: widget.orders is ControlNotificationsApi,
          hasSecurity: widget.accountSecurity != null,
          showTrust: ControlBackends.maybeOf(context)?.trust != null && (widget.access?.can(TrustPerm.read) ?? false),
          showRestrictions: ControlBackends.maybeOf(context)?.restrictions != null &&
              ((widget.access?.can(Perm.clientsBlock) ?? false) || (widget.access?.can(Perm.catalogWrite) ?? false)),
        );

  /// Applied once the permissions are known: while they load, or after a failed load (shown with a retry), the menu
  /// stays whole and the server answers for each section.
  bool _permits(ControlSection section) {
    final access = widget.access;
    final needed = section.readPermissions;
    return access?.me == null || needed.isEmpty || needed.any(access!.can);
  }

  List<ControlSection> get _destinations => ControlSection.values.where(_isVisible).toList();

  bool get _covered => _domain != null && _section != ControlSection.settings && _section != ControlSection.flags &&
      _section != ControlSection.infrastructure;

  String _label(Strings s, ControlSection section) => s[_domain?.labelKey(section) ?? section.labelKey];

  String _title(Strings s) => s[_covered ? _domain!.titleKey(_section) : _section.labelKey];

  Widget _body(Strings s, ControlSection section) {
    if (section == ControlSection.flags) {
      final flags = widget.flags;
      if (flags == null) return const SizedBox.shrink();
      return FlagsScreen(flags: flags, canChange: widget.access?.can(Perm.adminsManage) ?? false);
    }
    // Platform-wide, like the flags: the same screen in every direction.
    if (section == ControlSection.infrastructure) {
      return _showInfrastructure
          ? DatabaseInfrastructureScreen(key: const Key('section-infrastructure'), api: widget.registry!)
          : const SizedBox.shrink();
    }
    final domain = _domain;
    if (domain != null && section != ControlSection.settings) {
      return domain.covers(section) ? domain.body(section, go: _select) : const SizedBox.shrink();
    }
    return HomeServicesRouter(
      shell: widget,
      go: _select,
      openDisputes: _openDisputesSupport,
      disputesSegment: _disputesSegment,
      onSegment: (v) => setState(() => _disputesSegment = v),
      homeDraft: _homeDraft,
    ).build(s, section);
  }

  Widget _sidebar(Strings s, {required bool collapsed, VoidCallback? onToggleCollapse, bool popOnSelect = false}) =>
      ControlSidebar(
        destinations: _destinations,
        selected: _section,
        label: (d) => _label(s, d),
        onSelect: _select,
        collapsed: collapsed,
        onToggleCollapse: onToggleCollapse,
        popOnSelect: popOnSelect,
      );

  /// Permissions that failed to load hide guarded sections and actions; say so and let the operator ask again.
  Widget _withAccessState(Strings s, Widget sections) {
    final access = widget.access;
    return Column(
      children: [
        if (access != null && access.error != null)
          MaterialBanner(
            key: const Key('access-failed'),
            content: Text(s['accessFailed']),
            actions: [
              TextButton(key: const Key('access-retry'), onPressed: access.loading ? null : access.load, child: Text(s['retry'])),
            ],
          ),
        Expanded(key: const ValueKey('sections'), child: sections),
      ],
    );
  }

  Widget _header(Strings s, {required bool showAdminChip}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: Theme.of(context).dividerColor.withValues(alpha: 0.6),
          ),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: _section == ControlSection.overview ? const HeaderBrand() : Text(
              _title(s),
              key: const Key('shell-title'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          if (_isVisible(ControlSection.notifications)) NotificationsBell(key: const Key('header-bell'), onPressed: () => _select(ControlSection.notifications)),
          IconButton(
            key: const Key('theme-toggle'),
            tooltip: isDark ? 'Light' : 'Dark',
            icon: Icon(
              isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
            ),
            onPressed: () => widget.settings.setTheme(
              isDark ? ThemeMode.light : ThemeMode.dark,
            ),
          ),
          if (showAdminChip)
            InkWell(
              key: const Key('admin-chip'),
              borderRadius: BorderRadius.circular(24),
              onTap: () => _select(ControlSection.settings),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircleAvatar(
                      radius: 15,
                      backgroundColor: controlViolet,
                      child: const Text(
                        'A',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      s['adminTitle'],
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const Icon(Icons.expand_more, size: 18),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([...widget.domains, ?widget.flags]),
        builder: (context, _) {
          final available = [for (final d in widget.domains) if (d.available) d];
          // A direction that disappeared (sign-out, revoked access) falls back to Home Services.
          if (_domain != null && !available.contains(_domain)) _domain = null;
          if (!_isVisible(_section)) _section = _destinations.first;
          return PopScope(canPop: false, onPopInvokedWithResult: _onBack, child: _layout(context, available));
        },
      );

  Widget _layout(BuildContext context, List<ControlDomain> domains) {
    final s = Strings.of(context);
    return LayoutBuilder(
      builder: (context, bounds) {
        final wide =
            bounds.maxWidth >= 960 &&
            MediaQuery.textScalerOf(context).scale(16) <= 20;
        if (wide) {
          return Scaffold(
            body: Row(
              children: [
                _sidebar(
                  s,
                  collapsed: _collapsed,
                  onToggleCollapse: () =>
                      setState(() => _collapsed = !_collapsed),
                ),
                const VerticalDivider(width: 1),
                Expanded(
                  child: Column(
                    children: [
                      _header(s, showAdminChip: true),
                      if (domains.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 420),
                              child: DomainSwitch(domains: domains, selected: _domain, onSelect: _selectDomain),
                            ),
                          ),
                        ),
                      Expanded(child: _withAccessState(s, SectionStack(key: ValueKey(_domain?.id), current: _section.index, count: ControlSection.values.length, navigatorKey: (i) => _nestedKey(ControlSection.values[i]), build: (i) => ShellTitle(child: _body(s, ControlSection.values[i]))))),
                    ],
                  ),
                ),
              ],
            ),
          );
        }
        final primary = (_domain?.primaryMobile ?? ControlSection.primaryMobile).where(_isVisible).toList();
        final primaryIndex = primary.indexOf(_section);
        return Scaffold(
          key: _compactScaffoldKey,
          appBar: AppBar(
            title: Text(_title(s)),
            bottom: domains.isEmpty
                ? null
                : PreferredSize(
                    preferredSize: const Size.fromHeight(ZSpace.minTarget + ZSpace.sm),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.sm),
                      child: DomainSwitch(domains: domains, selected: _domain, onSelect: _selectDomain),
                    ),
                  ),
            actions: [
              if (_isVisible(ControlSection.notifications)) NotificationsBell(key: const Key('header-bell'), onPressed: () => _select(ControlSection.notifications)),
              IconButton(
                key: const Key('theme-toggle-compact'),
                icon: Icon(
                  Theme.of(context).brightness == Brightness.dark
                      ? Icons.light_mode_outlined
                      : Icons.dark_mode_outlined,
                ),
                onPressed: () => widget.settings.setTheme(
                  Theme.of(context).brightness == Brightness.dark
                      ? ThemeMode.light
                      : ThemeMode.dark,
                ),
              ),
            ],
          ),
          drawer: Drawer(
            child: _sidebar(s, collapsed: false, popOnSelect: true),
          ),
          body: _withAccessState(s, SectionStack(key: ValueKey(_domain?.id), current: _section.index, count: ControlSection.values.length, build: (i) => _body(s, ControlSection.values[i]))),
          bottomNavigationBar: NavigationBar(
            selectedIndex: primaryIndex >= 0 ? primaryIndex : primary.length,
            onDestinationSelected: (index) {
              if (index < primary.length) {
                _select(primary[index]);
              } else {
                _compactScaffoldKey.currentState?.openDrawer();
              }
            },
            destinations: [
              for (final d in primary)
                NavigationDestination(
                  key: Key(d.key),
                  icon: Icon(d.icon),
                  selectedIcon: Icon(d.selectedIcon),
                  label: s.nav(_domain?.labelKey(d) ?? d.labelKey),
                ),
              NavigationDestination(
                key: const Key('tab-more'),
                icon: const Icon(Icons.menu),
                selectedIcon: const Icon(Icons.menu),
                label: s['tabMore'],
              ),
            ],
          ),
        );
      },
    );
  }
}
