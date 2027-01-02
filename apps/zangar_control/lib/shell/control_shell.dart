import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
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
import 'nested_body.dart';
import 'section_stack.dart';
import 'section_back.dart';
import 'unsaved_guard.dart';
import '../admin/access.dart';
import '../admin/access_scope.dart';
import '../security_trust/trust_models.dart' show TrustPerm;
import '../ui/strings.dart';
import 'app_settings.dart';
import '../ui/localization/today_loc.dart';
import '../flags/platform_flags.dart';
import 'control_domain.dart';
import 'control_section.dart';
import 'control_sidebar.dart';
import 'control_phone_bar.dart';
import 'control_phone_nav.dart';
import 'phone_sub_page.dart';
import 'control_top_bar.dart';
import 'overview_stats.dart' show almatyWallNow;
import 'control_backends.dart';
import '../notifications/control_notifications_api.dart';
import 'shell_layout.dart';
import 'shell_page.dart';
import 'header_brand.dart';
import 'home_services_backends.dart';
import 'home_services_router.dart';
import 'platform_page.dart';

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
  /// Navigator of each section's content area; one key per direction and section so state is never shared.
  final Map<(ControlDomain?, ControlSection), GlobalKey<NavigatorState>> _nestedKeys = {};
  GlobalKey<NavigatorState> _nestedKey(ControlSection section) => _nestedKeys.putIfAbsent((_domain, section), GlobalKey<NavigatorState>.new);
  void _dropNavigator(int section) => _nestedKeys.remove((_domain, ControlSection.values[section]));
  final Map<(ControlDomain?, ControlSection), ValueNotifier<NestedPage>> _details = {};
  ValueNotifier<NestedPage> _detail(ControlSection section) => _details.putIfAbsent((_domain, section), () => ValueNotifier(NestedPage.none));
  final _subPages = PhoneSubPages();

  /// What each section's open page puts into the desktop top bar.
  final _pages = ShellPages();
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

  /// The tab of the open section returns to its root, asking an unsaved editor first.
  Future<void> _tap(ControlSection section) async {
    if (section != _section) return _select(section);
    final navigator = _nestedKey(section).currentState;
    while (navigator != null && _detail(section).value != NestedPage.none) {
      if (!await navigator.maybePop()) return;
      await WidgetsBinding.instance.endOfFrame;
    }
  }

  Future<void> _selectDomain(ControlDomain? domain) async {
    if (domain == _domain || !await _mayLeave(true)) return;
    setState(() => _domain = domain);
  }

  @override
  void dispose() {
    _subPages.dispose();
    _pages.dispose();
    for (final detail in _details.values) {
      detail.dispose();
    }
    super.dispose();
  }

  /// A part with a back bar of its own is left first.
  Future<void> _onBack(bool didPop, Object? result) => _subPages.back(
    _section,
    didPop: didPop,
    scaffold: _compactScaffoldKey.currentState,
    otherwise: () => handleSectionBack(
      didPop: didPop,
      scaffold: _compactScaffoldKey.currentState,
      nested: _nestedKey(_section).currentState,
      atHome: _section == _destinations.first,
      goHome: () {
        if (mounted) _select(_destinations.first);
      },
    ),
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
          hasCompanyQueue: widget.applications != null && (widget.access?.can(Perm.partnersManage) ?? true),
          hasSpecialistQueue: ControlBackends.maybeOf(context)?.specialistRequests != null,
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

  /// The sidebar order does not follow the enum: `overview` is always first, where Back ends.
  List<ControlSection> get _destinations => ControlSection.values.where(_isVisible).toList();

  bool get _covered => _domain != null && _section != ControlSection.settings && _section != ControlSection.flags &&
      _section != ControlSection.infrastructure;

  String _label(Strings s, ControlSection section) => s[_domain?.labelKey(section) ?? section.labelKey];

  /// Section titles of the V3.1 frames; the joint disputes and support entry is named after what it shows.
  String _title(Strings s) {
    if (_covered) return s[_domain!.titleKey(_section)];
    // The frame names the queue after what is in it.
    if (_section == ControlSection.moderation) return s['tabBusiness'];
    if (_section != ControlSection.disputesSupport) return s[_section.labelKey];
    final support = _disputesSegment == 1 && AccessScope.can(context, Perm.disputesResolve);
    return todayText(s, support ? 'support' : 'disputes');
  }

  Widget? _bell() => _isVisible(ControlSection.notifications)
      ? NotificationsBell(
          key: const Key('header-bell'),
          feed: widget.orders is ControlNotificationsApi ? widget.orders! as ControlNotificationsApi : null,
          readAgain: _section,
          onPressed: () => _select(ControlSection.notifications),
        )
      : null;

  String? _dateLine() => _section == ControlSection.overview
      ? MaterialLocalizations.of(context).formatFullDate(almatyWallNow(DateTime.now()))
      : null;

  Widget _body(Strings s, ControlSection section) {
    // Platform-wide: the same screens in every direction.
    if (section == ControlSection.flags || section == ControlSection.infrastructure) {
      return PlatformPage(
        section: section,
        flags: widget.flags,
        registry: _showInfrastructure ? widget.registry : null,
        canChange: widget.access?.can(Perm.adminsManage) ?? false,
      );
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

  Widget _sidebar(Strings s, {required bool collapsed, VoidCallback? onToggleCollapse, bool popOnSelect = false, double width = 256, Widget? header}) =>
      ControlSidebar(
        // Indicators are a section of their own only where Today does not carry them.
        destinations: [for (final d in _destinations) if (popOnSelect || d != ControlSection.indicators) d],
        width: width,
        header: header,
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

  Widget _header(Strings s, List<ControlDomain> domains) =>
      ValueListenableBuilder(valueListenable: _pages.of(_nestedKey(_section)), builder: (context, page, _) => _topBar(s, domains, page));

  Widget _topBar(Strings s, List<ControlDomain> domains, ShellPageEntry? page) => ControlTopBar(
    page: page,
    title: _title(s),
    subtitle: _dateLine(),
    domains: domains,
    selected: _domain,
    onSelectDomain: _selectDomain,
    onAccount: () => _select(ControlSection.settings),
    onToggleTheme: () => widget.settings.setTheme(
      Theme.of(context).brightness == Brightness.dark ? ThemeMode.light : ThemeMode.dark,
    ),
    bell: _bell(),
  );

  /// The tabs before «Ещё» with the section each opens; the queue tab stands for any of the queues.
  List<(ControlSection, ControlPhoneTab)> _tabs(Strings s) {
    final domain = _domain;
    final tabs = <(ControlSection, ControlPhoneTab)>[];
    for (final d in domain?.primaryMobile ?? ControlSection.primaryMobile) {
      final queue = domain == null && d == ControlSection.problems;
      final target = queue ? ControlSection.queues.where(_isVisible).firstOrNull : (_isVisible(d) ? d : null);
      if (target == null) continue;
      tabs.add((
        target,
        ControlPhoneTab(
          key: Key(queue ? 'tab-queues' : d.key),
          glyph: controlTabGlyph(d, beauty: domain != null),
          label: queue ? s['navQueues'] : s.nav(domain?.labelKey(d) ?? d.labelKey),
          active: queue ? ControlSection.queues.contains(_section) : _section == d,
        ),
      ));
    }
    return tabs;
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
                      _header(s, domains),
                      Expanded(child: _withAccessState(s, ShellPageSlot(pages: _pages, child: SectionStack(key: ValueKey(_domain?.id), current: _section.index, count: ControlSection.values.length, navigatorKey: (i) => _nestedKey(ControlSection.values[i]), onExpired: _dropNavigator, build: (i) => ShellTitle(child: _body(s, ControlSection.values[i])))))),
                    ],
                  ),
                ),
              ],
            ),
          );
        }
        final tabs = _tabs(s);
        final active = tabs.indexWhere((t) => t.$2.active);
        final drawerWidth = math.min(300.0, MediaQuery.sizeOf(context).width * 0.85);
        return ListenableBuilder(
          listenable: Listenable.merge([_subPages.of(_section), _detail(_section)]),
          builder: (context, _) => Scaffold(
          key: _compactScaffoldKey,
          // A pushed page brings its own bar and keeps the bottom tabs.
          appBar: _detail(_section).value != NestedPage.none
              ? null
              : phoneShellBar(
                  context,
                  phoneSectionPage(
                    context,
                    _subPages.of(_section).value,
                    domain: _domain,
                    section: _section,
                    title: _title(s),
                    onBack: () => _onBack(false, null),
                  ),
                  controlPhoneBar(context, title: _title(s), subtitle: _dateLine(), bell: _bell()),
                ),
          drawer: Drawer(
            width: drawerWidth,
            child: _sidebar(
              s,
              collapsed: false,
              popOnSelect: true,
              width: drawerWidth,
              header: domains.isEmpty
                  ? null
                  : DomainSwitch(
                      domains: domains,
                      selected: _domain,
                      onSelect: (domain) {
                        _compactScaffoldKey.currentState?.closeDrawer();
                        _selectDomain(domain);
                      },
                    ),
            ),
          ),
          body: _withAccessState(s, SectionStack(key: ValueKey(_domain?.id), current: _section.index, count: ControlSection.values.length, navigatorKey: (i) => _nestedKey(ControlSection.values[i]), onExpired: _dropNavigator, detail: (i) => _detail(ControlSection.values[i]), build: (i) => PhoneSubPageSlot(page: _subPages.of(ControlSection.values[i]), child: ShellTitle(child: _body(s, ControlSection.values[i]))))),
          bottomNavigationBar: shellTabs(_detail(_section).value, ControlPhoneNav(
            tabs: [
              for (final (_, tab) in tabs) tab,
              ControlPhoneTab(key: const Key('tab-more'), glyph: null, label: s['tabMore'], active: active < 0),
            ],
            onSelected: (index) {
              if (index < tabs.length) {
                _tap(tabs[index].$1);
              } else {
                _compactScaffoldKey.currentState?.openDrawer();
              }
            },
          )),
          ),
        );
      },
    );
  }
}
