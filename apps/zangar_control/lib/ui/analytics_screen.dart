import 'dart:convert';

import 'package:zangar_realtime/zangar_realtime.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../analytics/analytics_sample.dart';
import '../finance/finance_api.dart';
import 'finance_display.dart';
import 'wired/derive.dart';
import '../catalog/catalog_api.dart';
import '../orders/orders_api.dart';
import '../partners/partners_api.dart';
import '../disputes/models.dart' show ControlApiException;
import 'access_denied_screen.dart';
import 'section_layout.dart';
import 'analytics/analytics_finance_tab.dart';
import 'analytics/analytics_overview_tab.dart';
import 'analytics/analytics_reports_tab.dart';
import 'analytics/analytics_retention_tab.dart';
import '../admin/access.dart';
import '../analytics/analytics_reports_api.dart';
import 'analytics/analytics_people_tabs.dart';
import 'analytics/analytics_services_tab.dart';
import 'finance_v31.dart';
import 'strings.dart';
import '../realtime/live.dart';

/// Analytics section (slots 088-089, honest partial): aggregates computed over the
/// already-loaded newest-first control samples (orders ≤200, payments ≤500).
/// The references' period ranges, previous-period deltas, registered-user counts
/// and export have no backend source and are not faked; the sample limits are
/// stated on screen. Slots 090-096 (clients/business/specialists/services/
/// retention/reports) use the period-aware server API when [reports] and
/// `ANALYTICS_READ` are present.
class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({
    super.key,
    required this.api,
    this.finance,
    this.catalog,
    this.partners,
    this.reports,
    this.access,
    this.onGoHome,
    this.onGoSettings,
  });
  final ControlOrdersApi api;

  /// Overrides the client derived from [api] (tests).
  final FinanceApi? finance;
  final CatalogApi? catalog;
  final PartnersApi? partners;

  /// Retention (095) and reports (096); the tabs also need `ANALYTICS_READ` from [access].
  final AnalyticsReportsApi? reports;
  final ControlAccess? access;
  final VoidCallback? onGoHome;
  final VoidCallback? onGoSettings;

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  AnalyticsSample _sample = const AnalyticsSample();
  List<ControlOrder>? get _orders => _sample.orders;
  int _tab = 0; // 0 overview, 1 clients, 2 business, 3 specialists, 4 services, 5 finance
  Object? _error;
  bool _loading = true;
  int _days = 30;

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _load(Strings.of(context).lang);
    }
  }

  Future<void> _load(String lang) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final sample = await AnalyticsSample.load(widget.api, lang, catalog: widget.catalog, partners: widget.partners);
      if (!mounted) return;
      final direct = await isDirectPlatform(widget.finance ?? deriveFinance(widget.api));
      if (!mounted) return;
      setState(() {
        _direct = direct;
        _sample = sample;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (e is ControlApiException && (e.status == 401 || e.forbidden)) {
          _sample = const AnalyticsSample();
        }
        _error = e;
        _loading = false;
      });
    }
  }

  bool _direct = false;
  AnalyticsReportsApi? get _reports => widget.reports ?? deriveAnalyticsReports(widget.api);
  bool get _hasReports => _reports != null && widget.access?.can(Perm.analyticsRead) == true;

  Future<void> _refreshLive() {
    final lang = Strings.of(context).lang;
    return silently(() => AnalyticsSample.load(widget.api, lang, catalog: widget.catalog, partners: widget.partners), (
      sample,
    ) {
      if (!mounted || _loading) return;
      setState(() {
        _sample = sample;
        _error = null;
      });
    });
  }

  @override
  Widget build(BuildContext context) => V31Surface(
    child: Builder(
      builder: (context) =>
          RealtimeRefresh(topics: LiveTopics.finance, onRefresh: _refreshLive, child: _screen(context)),
    ),
  );

  Widget _screen(BuildContext context) {
    final access = widget.access;
    if (access == null) return _content(context);
    return ListenableBuilder(listenable: access, builder: (context, _) => _content(context));
  }

  Widget _content(BuildContext context) {
    final s = Strings.of(context);
    final orders = _orders;
    final tabs = [
      ('ana-tab-overview', s['anaTabOverview']),
      ('ana-tab-clients', s['anaTabClients']),
      ('ana-tab-business', s['anaTabBusiness']),
      ('ana-tab-specialists', s['anaTabSpecialists']),
      ('ana-tab-services', s['anaTabServices']),
      ('ana-tab-finance', s['anaTabFinance']),
      if (_hasReports) ('ana-tab-retention', s['anaTabRetention']),
      if (_hasReports) ('ana-tab-reports', s['anaTabReports']),
    ];
    final tab = _tab < tabs.length ? _tab : 0;
    final compact = isCompactWidth(context);
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The shell's top bar carries the title; a phone keeps the line under it with the action.
          if (compact) SectionHeader(title: s['tabAnalytics'], subtitle: s['anaSubtitle']),
          V31Chips(
            chips: [
              for (var i = 0; i < tabs.length; i++)
                KeyedSubtree(
                  key: Key(tabs[i].$1),
                  child: V31Chip(label: tabs[i].$2, selected: tab == i, onTap: () => setState(() => _tab = i)),
                ),
            ],
          ),
          if (_sample.incomplete)
            Padding(
              key: const Key('ana-incomplete'),
              padding: const EdgeInsets.all(ZSpace.md),
              child: Text(
                '${s['anaPartial']} ${s['anaMissing']}: ${[for (final name in _sample.failed) s['anaSet.$name']].join(', ')}.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.error),
              ),
            ),
          Expanded(
            child: _loading && orders == null
                ? ListView(
                    padding: const EdgeInsets.all(ZSpace.md),
                    children: [
                      for (var i = 0; i < 3; i++)
                        const Padding(
                          padding: EdgeInsets.only(bottom: ZSpace.md),
                          child: ZSkeleton(height: 96),
                        ),
                    ],
                  )
                : (_error != null && orders == null)
                ? _errorBody(s)
                : tab == 0
                ? RefreshIndicator(
                    onRefresh: () => _load(s.lang),
                    child: AnalyticsOverviewTab(
                      sample: _sample,
                      orders: orders ?? const [],
                      days: _days,
                      onDays: (d) => setState(() => _days = d),
                      csv: _hasReports ? _ordersCsv : null,
                    ),
                  )
                : _tabBody(s, orders ?? const [], tab),
          ),
        ],
      ),
    );
  }

  Future<String> _ordersCsv(DateTime from, DateTime to) async {
    final report = await _reports!.exportCsv(ReportParams(type: 'orders', from: from, to: to, group: 'day'));
    return utf8.decode(report.bytes);
  }

  Widget _tabBody(Strings s, List<ControlOrder> orders, int tab) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return ListView(
      key: Key('ana-tab-scroll-$tab'),
      padding: EdgeInsets.zero,
      children: [
        Padding(
          padding: const EdgeInsets.all(ZSpace.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              switch (tab) {
                1 => AnalyticsClientsTab(sample: _sample),
                2 => AnalyticsBusinessTab(sample: _sample, orders: orders),
                3 => AnalyticsSpecialistsTab(sample: _sample),
                4 => AnalyticsServicesTab(sample: _sample),
                6 => AnalyticsRetentionTab(key: const Key('ana-retention'), api: _reports!),
                7 => AnalyticsReportsTab(key: const Key('ana-reports'), api: _reports!, catalog: widget.catalog, partners: widget.partners),
                _ => AnalyticsFinanceTab(sample: _sample, direct: _direct),
              },
              // The reports frame ends with its cards.
              if (tab != 7) ...[
              const SizedBox(height: ZSpace.md),
              Text(
                s[_sample.ledgerIncomplete && !_direct ? 'anaNoteLedgerGap' : 'anaNote'],
                style: t.bodySmall?.copyWith(color: z.muted),
              ),
              const SizedBox(height: ZSpace.xs),
              Text(s['anaNoPeriod'], style: t.bodySmall?.copyWith(color: z.muted)),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _errorBody(Strings s) {
    final e = _error;
    if (e is ControlApiException && e.forbidden) {
      return AccessDeniedScreen(key: const Key('forbidden'), onHome: widget.onGoHome, onSettings: widget.onGoSettings);
    }
    return ZErrorState(
      key: const Key('ana-error'),
      title: s['dirFailed'],
      message: s['dirFailed'],
      retryLabel: s['retry'],
      onRetry: () => _load(s.lang),
    );
  }
}
