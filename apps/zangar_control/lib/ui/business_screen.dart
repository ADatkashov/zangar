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
import 'finance_screen.dart';
import 'access_denied_screen.dart';
import 'onboarding_screen.dart';
import '../shell/shell_layout.dart';
import 'business_parts.dart';
import 'kpi_tiles.dart';
import 'strings.dart';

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
  });
  final PartnersApi partners;
  final ControlOrdersApi? orders;
  final ApplicationsApi? applications;
  final VoidCallback? onGoHome;
  final VoidCallback? onGoSettings;

  @override
  State<BusinessScreen> createState() => _BusinessScreenState();
}

class _BusinessScreenState extends State<BusinessScreen> {
  int _segment = 0; // 0 companies, 1 applications
  List<Partner>? _items;
  Object? _error;
  bool _loading = true;
  String _query = '';
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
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
      MaterialPageRoute<void>(
        builder: (_) => OnboardingScreen(api: widget.partners),
      ),
    );
  }

  Partner? _performanceFor;
  Partner? _historyFor;

  Future<void> _showFacts(Partner p) async {
    final s = Strings.of(context);
    final action = await showDialog<_CompanyAction>(
      context: context,
      builder: (_) => AlertDialog(
        scrollable: true,
        title: Text(s['bizFacts']),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                p.tradeName?.trim().isNotEmpty == true ? p.tradeName! : p.name,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: ZSpace.sm),
              _factRow(s['bizThCity'], p.city ?? '—'),
              _factRow(s['bizThServices'], '${p.servicesCount}'),
              _factRow(s['bizThOrders'], '${p.ordersCount}'),
              _factRow(s['bizThSpecialists'], '${p.specialistsCount}'),
              if (p.createdAt != null)
                _factRow(s['bizThCreated'], formatWhen(s.lang, p.createdAt!)),
              if ((p.phone ?? '').isNotEmpty) _factRow(s['bizPhone'], p.phone!),
              const Divider(height: 18),
              Text(
                s['bizThSpecialists'],
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: ZSpace.xs),
              FutureBuilder<List<Specialist>>(
                future: widget.partners.specialists(p.id),
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const ZSkeleton(height: 48);
                  }
                  final team = snapshot.data ?? const <Specialist>[];
                  if (snapshot.hasError) return Text(s['dirFailed']);
                  if (team.isEmpty) return Text(s['specialistNoTeam']);
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final sp in team)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            children: [
                              Icon(
                                sp.linked ? Icons.link : Icons.link_off,
                                size: 16,
                                color: const Color(0xFF7939E4),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  sp.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Flexible(
                                child: Text(
                                  sp.linked
                                      ? s['onbLinked']
                                      : s['onbNotLinked'],
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        actions: [
          if (widget.orders is PartnerAccrualApi)
            TextButton.icon(
              key: const Key('biz-accrual'),
              onPressed: () =>
                  Navigator.of(context).pop(_CompanyAction.accrual),
              icon: const Icon(Icons.payments_outlined),
              label: Text(s['finPayoutDetails']),
            ),
          if (widget.orders is OrderHistoryApi)
            TextButton.icon(
              key: const Key('biz-orders'),
              onPressed: () => Navigator.of(context).pop(_CompanyAction.orders),
              icon: const Icon(Icons.history),
              label: Text(s['spOrdersHistory']),
            ),
          if (widget.partners is PerformanceApi)
            TextButton.icon(
              key: const Key('biz-performance'),
              onPressed: () => Navigator.of(context).pop(_CompanyAction.rating),
              icon: const Icon(Icons.star_outline),
              label: Text(s['perfTitle']),
            ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(s['close']),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (action == _CompanyAction.accrual &&
        widget.orders is PartnerAccrualApi) {
      await showPartnerAccrual(context, widget.orders!, p.id);
      return;
    }
    setState(() {
      _performanceFor = action == _CompanyAction.rating ? p : null;
      _historyFor = action == _CompanyAction.orders ? p : null;
    });
  }

  Widget _factRow(String label, String value) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: t.bodyMedium?.copyWith(color: z.muted)),
          ),
          Flexible(
            child: Text(
              value,
              style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }

  bool _isNew(Partner p, DateTime now) =>
      p.createdAt != null &&
      !p.createdAt!.isBefore(now.subtract(const Duration(days: 7)));

  @override
  Widget build(BuildContext context) {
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
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final all = _items;
    final now = DateTime.now();
    final visible = all == null
        ? const <Partner>[]
        : [
            for (final p in all)
              if (_query.trim().isEmpty ||
                  '${p.name} ${p.tradeName ?? ''} ${p.city ?? ''}'
                      .toLowerCase()
                      .contains(_query.trim().toLowerCase()))
                p,
          ];
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              ZSpace.md,
              ZSpace.md,
              ZSpace.md,
              0,
            ),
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
                          style: t.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      Text(
                        s['bizSubtitle'],
                        key: const Key('biz-subtitle'),
                        maxLines: sectionSubtitleLines(context),
                        overflow: TextOverflow.ellipsis,
                        style: t.bodyMedium?.copyWith(color: z.muted),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  key: const Key('biz-refresh'),
                  tooltip: s['refresh'],
                  onPressed: _loading ? null : _load,
                  icon: const Icon(Icons.refresh),
                ),
                const SizedBox(width: ZSpace.xs),
                if (MediaQuery.sizeOf(context).width < 700)
                  IconButton.filled(
                    key: const Key('biz-create-partner'),
                    tooltip: s['bizCreate'],
                    onPressed: _createPartner,
                    icon: const Icon(Icons.add),
                  )
                else
                  IntrinsicWidth(
                    child: FilledButton.icon(
                      key: const Key('biz-create-partner'),
                      onPressed: _createPartner,
                      icon: const Icon(Icons.add),
                      label: Text(s['bizCreate']),
                    ),
                  ),
              ],
            ),
          ),
          BusinessSegments(
            segment: _segment,
            companiesCount: all?.length ?? 0,
            showApplications: widget.applications != null,
            onChanged: (v) => setState(() => _segment = v),
          ),
          Expanded(
            child: _segment == 1 && widget.applications != null
                ? ApplicationsScreen(
                    key: const Key('biz-applications'),
                    api: widget.applications!,
                  )
                : _companies(s, all, visible, now),
          ),
        ],
      ),
    );
  }

  Widget _companies(
    Strings s,
    List<Partner>? all,
    List<Partner> visible,
    DateTime now,
  ) {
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            ZSpace.md,
            ZSpace.sm,
            ZSpace.md,
            0,
          ),
          child: KpiGrid(
            tiles: [
              KpiTile(
                key: const Key('kpi-biz-total'),
                label: s['bizTotal'],
                value: items.length >= 500
                    ? '≥${items.length}'
                    : '${items.length}',
                icon: Icons.business_outlined,
                tint: const Color(0xFF7939E4),
              ),
              KpiTile(
                key: const Key('kpi-biz-services'),
                label: s['bizWithServices'],
                value: '${items.where((p) => p.servicesCount > 0).length}',
                icon: Icons.handyman_outlined,
                tint: const Color(0xFF2FA46E),
              ),
              KpiTile(
                key: const Key('kpi-biz-new'),
                label: s['bizNew7'],
                value: '${items.where((p) => _isNew(p, now)).length}',
                icon: Icons.auto_awesome_outlined,
                tint: const Color(0xFF7939E4),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            ZSpace.md,
            ZSpace.sm,
            ZSpace.md,
            ZSpace.sm,
          ),
          child: TextField(
            key: const Key('companies-search'),
            controller: _search,
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: s['bizSearchHint'],
              prefixIcon: const Icon(Icons.search),
              isDense: true,
            ),
          ),
        ),
        Expanded(
          child: visible.isEmpty
              ? ZEmptyState(
                  key: const Key('companies-empty'),
                  title: s['bizEmpty'],
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: LayoutBuilder(
                    builder: (context, bounds) {
                      final wide =
                          bounds.maxWidth >= 700 &&
                          MediaQuery.textScalerOf(context).scale(16) <= 20;
                      return wide
                          ? CompanyTable(items: visible, onOpen: _showFacts)
                          : CompanyCards(items: visible, onOpen: _showFacts);
                    },
                  ),
                ),
        ),
      ],
    );
  }
}

enum _CompanyAction { orders, rating, accrual }
