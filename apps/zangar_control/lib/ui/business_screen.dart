import '../admin/access_scope.dart';
import '../admin/access.dart';
import 'package:zangar_realtime/zangar_realtime.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../applications/applications_api.dart';
import '../applications/applications_screen.dart';
import '../disputes/models.dart';
import '../partners/partners_api.dart';
import '../partners/performance.dart';
import 'performance_screen.dart';
import '../orders/orders_api.dart';
import 'specialist_history.dart';
import '../finance/finance_api.dart';
import 'finance_display.dart';
import 'finance_screen.dart';
import 'wired/derive.dart';
import 'access_denied_screen.dart';
import 'onboarding_screen.dart';
import '../shell/shell_layout.dart';
import 'business_parts.dart';
import 'business_specialists.dart';
import 'company_card_screen.dart';
import 'company_panel.dart';
import 'localization/people_loc.dart';
import 'people_v31.dart';
import 'strings.dart';
import '../net/server_caps.dart';
import '../realtime/live.dart';

/// Business section (slots 015-017, 025): connected companies list with derived
/// activity counters, onboarding applications, and partner creation on the existing
/// onboarding flow. No dedicated companies-list reference exists in the package —
/// the composition follows the shared Control table pattern (orders/clients).
class BusinessScreen extends StatefulWidget {
  const BusinessScreen({
    super.key,
    required this.partners,
    this.orders,
    this.applications,
    this.onGoHome,
    this.onGoSettings,
    this.finance,
  });

  /// Overrides the client derived from [orders] (tests).
  final FinanceApi? finance;
  final PartnersApi partners;
  final ControlOrdersApi? orders;
  final ApplicationsApi? applications;
  final VoidCallback? onGoHome;
  final VoidCallback? onGoSettings;

  @override
  State<BusinessScreen> createState() => _BusinessScreenState();
}

class _BusinessScreenState extends State<BusinessScreen> {
  int _segment = 0; // 0 companies, 1 applications, 2 specialists
  String? _selected;
  List<Partner>? _items;
  Object? _error;
  bool _loading = true;
  String _query = '';
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
    _loadMode();
  }

  /// Direct mode has no partner accruals.
  bool _direct = false;

  Future<void> _loadMode() async {
    final orders = widget.orders;
    final direct = await isDirectPlatform(widget.finance ?? (orders == null ? null : deriveFinance(orders)));
    if (mounted) setState(() => _direct = direct);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await widget.partners.partners();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (e is ControlApiException && (e.status == 401 || e.forbidden)) {
          _items = null;
        }
        _error = e;
        _loading = false;
      });
    }
  }

  void _createPartner() {
    Navigator.of(context).push(
      OnboardingScreen.route(widget.partners),
    );
  }

  Partner? _performanceFor;
  Partner? _historyFor;

  Future<void> _showFacts(Partner p) async {
    final action = await Navigator.of(context).push<CompanyAction>(
      MaterialPageRoute<CompanyAction>(
        builder: (_) => CompanyCardScreen(
          partner: p,
          partners: widget.partners,
          actions: {
            if (widget.orders is PartnerAccrualApi && !_direct && AccessScope.can(context, Perm.financeRead))
              CompanyAction.accrual,
            if (widget.orders is OrderHistoryApi) CompanyAction.orders,
            if (widget.partners is PerformanceApi) CompanyAction.rating,
          },
        ),
      ),
    );
    if (!mounted) return;
    if (action == CompanyAction.accrual &&
        widget.orders is PartnerAccrualApi) {
      await showPartnerAccrual(context, widget.orders!, p.id);
      return;
    }
    setState(() {
      _performanceFor = action == CompanyAction.rating ? p : null;
      _historyFor = action == CompanyAction.orders ? p : null;
    });
  }

  bool _isNew(Partner p, DateTime now) =>
      p.createdAt != null &&
      !p.createdAt!.isBefore(now.subtract(const Duration(days: 7)));

  Future<void> _refreshLive() => silently(widget.partners.partners, (items) {
    if (!mounted) return;
    setState(() {
      _items = items;
      _error = null;
      _loading = false;
    });
  });

  @override
  Widget build(BuildContext context) => RealtimeRefresh(
    topics: LiveTopics.business,
    onRefresh: _refreshLive,
    child: PeopleTheme(
      builder: (context) => LayoutBuilder(builder: (context, bounds) => _screen(context, bounds.maxWidth)),
    ),
  );

  Widget _screen(BuildContext context, double width) {
    final partner = _historyFor;
    if (partner != null && widget.orders != null) {
      return SpecialistHistory.company(
        company: partner,
        api: widget.orders!,
        onBack: () => setState(() => _historyFor = null),
      );
    }
    final company = _performanceFor;
    if (company != null) {
      return PerformanceScreen(
        api: widget.partners as PerformanceApi,
        id: company.id,
        specialist: false,
        name: company.tradeName ?? company.name,
        subtitle: company.city ?? company.name,
        onBack: () => setState(() => _performanceFor = null),
        onProfile: () => _showFacts(company),
      );
    }
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final framed = isFramed(context, width);
    final side = framed ? 24.0 : ZSpace.md;
    final manage = AccessScope.can(context, Perm.partnersManage);
    final applications = widget.applications != null && manage;
    final segments = BusinessSegments(
      segment: _segment,
      showApplications: applications,
      onChanged: (v) => setState(() => _segment = v),
    );
    final refresh = IconButton(
      key: const Key('biz-refresh'),
      tooltip: s['refresh'],
      onPressed: _loading ? null : _load,
      icon: const Icon(Icons.refresh),
    );
    final Widget? create = !manage
        ? null
        : MediaQuery.sizeOf(context).width < 700
        ? IconButton.filled(
            key: const Key('biz-create-partner'),
            tooltip: s['bizCreate'],
            onPressed: _createPartner,
            icon: const Icon(Icons.add),
          )
        : IntrinsicWidth(
            child: FilledButton.icon(
              key: const Key('biz-create-partner'),
              style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(48, 48))),
              onPressed: _createPartner,
              icon: const Icon(Icons.add),
              label: Text(PeopleStrings.of(context)['createCompany']),
            ),
          );
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The shell already names the section; the frame starts with the switch and the primary action.
          if (framed)
            Padding(
              padding: EdgeInsets.fromLTRB(side, 24, side, 12),
              child: Row(
                children: [
                  Expanded(child: segments),
                  refresh,
                  if (create != null) ...[const SizedBox(width: 8), create],
                ],
              ),
            )
          else ...[
            Padding(
              padding: EdgeInsets.fromLTRB(side, ZSpace.md, side, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (!isShellCompact(context))
                          Text(
                            s['tabBusiness'],
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: ZV31Text.title.copyWith(color: z.ink),
                          ),
                        Text(
                          s['bizSubtitle'],
                          key: const Key('biz-subtitle'),
                          maxLines: sectionSubtitleLines(context),
                          overflow: TextOverflow.ellipsis,
                          style: ZV31Text.body.copyWith(color: z.inkMuted),
                        ),
                      ],
                    ),
                  ),
                  refresh,
                  if (create != null) ...[const SizedBox(width: ZSpace.xs), create],
                ],
              ),
            ),
            Padding(padding: EdgeInsets.symmetric(horizontal: side, vertical: 4), child: segments),
          ],
          Expanded(
            child: switch (_segment) {
              1 when applications => ApplicationsScreen(key: const Key('biz-applications'), api: widget.applications!),
              2 => BusinessSpecialists(partners: widget.partners, orders: widget.orders),
              _ => _companies(context, width, framed),
            },
          ),
        ],
      ),
    );
  }

  Widget _companies(BuildContext context, double width, bool framed) {
    final s = Strings.of(context);
    final p = PeopleStrings.of(context);
    final all = _items;
    if (_loading && all == null) {
      return ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          for (var i = 0; i < 3; i++)
            const Padding(
              padding: EdgeInsets.only(bottom: ZSpace.md),
              child: ZSkeleton(height: 84),
            ),
        ],
      );
    }
    final e = _error;
    if (e != null && all == null) {
      if (e is ControlApiException && e.forbidden) {
        return AccessDeniedScreen(
          key: const Key('forbidden'),
          onHome: widget.onGoHome,
          onSettings: widget.onGoSettings,
        );
      }
      return ZErrorState(
        key: const Key('companies-error'),
        title: s['dirFailed'],
        message: s['dirFailed'],
        retryLabel: s['retry'],
        onRetry: _load,
      );
    }
    final items = all ?? const <Partner>[];
    final now = DateTime.now();
    final query = _query.trim().toLowerCase();
    final visible = [
      for (final x in items)
        if (query.isEmpty || '${x.name} ${x.tradeName ?? ''} ${x.city ?? ''}'.toLowerCase().contains(query)) x,
    ];
    final wide = width >= 700 && MediaQuery.textScalerOf(context).scale(16) <= 20;
    final panel = framed && width >= sidePanelFrom;
    final selected = panel ? visible.where((x) => x.id == _selected).firstOrNull : null;
    final header = <Widget>[
      PKpiRow(
        tiles: [
          PKpi(
            key: const Key('kpi-biz-total'),
            label: s['bizTotal'],
            value: items.length >= ServerCaps.partners ? '≥${items.length}' : '${items.length}',
          ),
          PKpi(
            key: const Key('kpi-biz-services'),
            label: s['bizWithServices'],
            value: '${items.where((x) => x.servicesCount > 0).length}',
          ),
          PKpi(
            key: const Key('kpi-biz-new'),
            label: s['bizNew7'],
            value: '${items.where((x) => _isNew(x, now)).length}',
          ),
        ],
      ),
      const SizedBox(height: 12),
      KeyedSubtree(
        key: const Key('companies-search'),
        child: PSearch(
          controller: _search,
          hint: p['searchCompany'],
          onChanged: (v) => setState(() => _query = v),
        ),
      ),
      const SizedBox(height: 12),
      if (visible.isEmpty) ZEmptyState(key: const Key('companies-empty'), title: s['bizEmpty']),
    ];
    final list = RefreshIndicator(
      onRefresh: _load,
      child: visible.isEmpty
          ? ListView(padding: const EdgeInsets.all(ZSpace.md), children: header)
          : wide
          ? CompanyTable(
              items: visible,
              header: header,
              selected: selected?.id,
              padding: EdgeInsets.fromLTRB(framed ? 24 : ZSpace.md, 0, selected == null ? (framed ? 24 : ZSpace.md) : 0, 24),
              // Beside the side panel a tap selects; otherwise it opens the card.
              onOpen: panel ? (x) => setState(() => _selected = x.id) : _showFacts,
            )
          : CompanyCards(items: visible, header: header, onOpen: _showFacts),
    );
    if (selected == null) return list;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: list),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 24, 24),
          child: CompanySidePanel(
            key: ValueKey(selected.id),
            partner: selected,
            partners: widget.partners,
            onOpen: () => _showFacts(selected),
          ),
        ),
      ],
    );
  }
}
