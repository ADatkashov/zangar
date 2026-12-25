import 'commercial.dart';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../finance/finance_api.dart';
import '../orders/orders_api.dart';
import '../disputes/models.dart' show ControlApiException;
import 'access_denied_screen.dart';
import 'section_layout.dart';
import 'amount_format.dart';
import 'strings.dart';
import 'table/table_strings.dart';

import 'finance_display.dart';
import 'payment_details.dart';
import 'payment_export.dart';
import 'finance_payouts.dart';
import 'finance_payments.dart';
import 'finance_reports.dart';
import 'localization/loc.dart';
import 'ops/finance_export_dialog.dart';
import 'ops/manual_returns_view.dart';
import 'ops/payment_mode_view.dart';
import 'ops/reconciliation_view.dart';
import 'ops/payments_view.dart';
import 'ops/payouts_view.dart';
import 'ops/refunds_view.dart';
import 'wired/derive.dart';
import 'section_tab.dart';
export 'partner_accrual.dart' show showPartnerAccrual;

/// Finance section (slots 061-066). With the finance backend: server-paged payments, payment card with refund, refunds,
/// accruals and CSV export. Without it (fakes) the screen keeps the list over the latest 500 payments. Reports always use
/// that list. Partner accruals are not completed transfers.
class FinanceScreen extends StatefulWidget {
  const FinanceScreen({
    super.key,
    required this.api,
    this.onGoHome,
    this.onGoSettings,
    this.finance,
  });
  final ControlOrdersApi api;

  /// Overrides the client derived from [api] (tests).
  final FinanceApi? finance;
  final VoidCallback? onGoHome;
  final VoidCallback? onGoSettings;

  @override
  State<FinanceScreen> createState() => _FinanceScreenState();
}

class _FinanceScreenState extends State<FinanceScreen> {
  List<ControlPayment>? _items;
  Object? _error;
  bool _loading = true;
  String _query = '';
  int _segment = 0; // 0 all, 1 refunds, 2 failures
  int _topTab = 0; // 0 payments, 1 payouts, 2 reports, 3 refunds, 4 manual returns, 5 reconciliation, 6 payment mode

  /// Platform mode; null while unknown (the online screens stay). [_modeLoading] holds the tabs until it answers once.
  String? _platformMode;
  late bool _modeLoading = _finance != null;
  String? _statusFilter;
  String? _returnFilter;
  bool get _direct => _platformMode == 'direct';
  late final FinanceApi? _finance = widget.finance ?? deriveFinance(widget.api);
  int _reload = 0;
  bool _requested = false;
  Future<List<ControlPayout>>? _payoutsFuture;
  String _payoutQuery = '';
  final _search = TextEditingController();
  final _payoutSearch = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (_finance == null) {
      _load();
    } else {
      _loadMode(_finance);
    }
  }

  Future<void> _loadMode(FinanceApi api) async {
    String? mode;
    try {
      mode = (await api.paymentMode()).mode;
    } on Object {
      mode = null; // the mode tab shows the error and offers a retry
    }
    if (!mounted) return;
    setState(() {
      _platformMode = mode;
      _modeLoading = false;
    });
  }

  void _setMode(PaymentModeInfo info) {
    if (info.mode == _platformMode) return;
    setState(() => _platformMode = info.mode);
  }

  void _openPayments(String status) {
    setState(() => _statusFilter = status);
    _select(0);
    setState(() => _reload++);
  }

  void _openReturns(String state) {
    setState(() => _returnFilter = state);
    _select(4);
    setState(() => _reload++);
  }

  /// The legacy list is read for the reports tab only when the finance backend serves the other tabs.
  void _select(int tab) {
    // A filter set by the reconciliation applies to one visit only.
    if (tab != _topTab) {
      if (_topTab == 0) _statusFilter = null;
      if (_topTab == 4) _returnFilter = null;
    }
    setState(() => _topTab = tab);
    if (tab == 2 && _finance != null && !_requested) _load();
  }

  @override
  void dispose() {
    _search.dispose();
    _payoutSearch.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    _requested = true;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await widget.api.payments();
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

  bool _inSegment(ControlPayment p) => switch (_segment) {
    1 =>
      p.hasRefund || p.status == 'refunded' || p.status == 'partially_refunded',
    2 => p.status == 'failed' || p.status == 'cancelled',
    _ => true,
  };

  bool _matches(ControlPayment p) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return '${p.orderNumber} ${p.serviceTitle} ${p.partnerName} ${p.intentId}'
        .toLowerCase()
        .contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final l = Loc.of(context);
    final all = _items;
    final visible = [
      for (final p in all ?? const <ControlPayment>[])
        if (_inSegment(p) && _matches(p)) p,
    ];
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: _finance == null || _topTab == 2 || _topTab > 3
                ? s['tabFinance']
                : TableStrings.of(context)[switch (_topTab) { 1 => 'payoutTitle', 3 => 'refundTitle', _ => 'finTitle' }],
            subtitle: _direct ? l['pay.subtitle'] : s['finSubtitle'],
            actions: [
              if (_finance != null)
                _exportButton(context, _finance)
              else if (_topTab == 0)
                IconButton(
                  key: const Key('fin-export'),
                  tooltip: s['finExport'],
                  onPressed: (_loading || all == null)
                      ? null
                      : () => showPaymentExport(context, s, visible),
                  icon: const Icon(Icons.download_outlined),
                ),
              IconButton(
                key: const Key('fin-refresh'),
                tooltip: s['refresh'],
                onPressed: _finance != null && _topTab != 2
                    ? () => setState(() => _reload++)
                    : _loading && _topTab != 1
                    ? null
                    : () => _topTab == 1
                          ? setState(() => _payoutsFuture = null)
                          : _load(),
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          ScrollableTabs(
            children: [
              KeyedSubtree(
                key: const Key('fin-tab-payments'),
                child: SectionTab(
                  label: s['finTabPayments'],
                  selected: _topTab == 0,
                  onTap: () => _select(0),
                ),
              ),
              if (_finance != null && !_direct)
                KeyedSubtree(
                  key: const Key('fin-tab-refunds'),
                  child: SectionTab(
                    label: l['op.tabRefunds'],
                    selected: _topTab == 3,
                    onTap: () => _select(3),
                  ),
                ),
              // Returns and reconciliation exist in both modes: unfinished direct payments are still finished directly.
              if (_finance != null && _platformMode != null) ...[
                KeyedSubtree(
                  key: const Key('fin-tab-returns'),
                  child: SectionTab(label: l['pay.returns.tab'], selected: _topTab == 4, onTap: () => _select(4)),
                ),
                KeyedSubtree(
                  key: const Key('fin-tab-reconciliation'),
                  child: SectionTab(label: l['pay.rec.tab'], selected: _topTab == 5, onTap: () => _select(5)),
                ),
              ],
              // No accruals to or from partners in direct mode.
              if (!_direct)
                KeyedSubtree(
                  key: const Key('fin-tab-payouts'),
                  child: SectionTab(
                    label: s['finTabPayouts'],
                    selected: _topTab == 1,
                    onTap: () => _select(1),
                  ),
                ),
              KeyedSubtree(
                key: const Key('fin-tab-reports'),
                child: SectionTab(
                  label: s['finTabReports'],
                  selected: _topTab == 2,
                  onTap: () => _select(2),
                ),
              ),
              if (_finance != null)
                KeyedSubtree(
                  key: const Key('fin-tab-mode'),
                  child: SectionTab(label: l['pay.pm.tab'], selected: _topTab == 6, onTap: () => _select(6)),
                ),
              if (widget.api is HttpControlOrdersApi && !_direct)
                KeyedSubtree(
                  key: const Key('fin-rules'),
                  child: SectionTab(
                    label: commercialTitle(context),
                    selected: false,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => CommercialPage(
                          api: widget.api as HttpControlOrdersApi,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const Divider(height: 1),
          Expanded(child: _modeLoading ? _skeletons() : _content(s, all, visible)),
        ],
      ),
    );
  }

  /// Labelled like ref 096; an icon on a phone.
  Widget _exportButton(BuildContext context, FinanceApi finance) {
    final label = Loc.of(context)['op.export'];
    void open() => showDialog<void>(
      context: context,
      builder: (_) => FinanceExportDialog(
        api: finance,
        direct: _direct,
        initialKind: switch (_topTab) { 1 => 'payouts', 3 => 'refunds', _ => 'payments' },
      ),
    );
    if (isCompactWidth(context)) {
      return IconButton(key: const Key('fin-export'), tooltip: label, onPressed: open, icon: const Icon(Icons.download_outlined));
    }
    return OutlinedButton.icon(
      key: const Key('fin-export'),
      style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(0, 48))),
      onPressed: open,
      icon: const Icon(Icons.download_outlined),
      label: Text(label),
    );
  }

  /// The content of the selected tab.
  Widget _content(Strings s, List<ControlPayment>? all, List<ControlPayment> visible) {
    final finance = _finance;
    if (finance != null && _topTab != 2) {
      return KeyedSubtree(
        key: ValueKey((_topTab, _reload, _topTab != 6 && _direct)),
        child: switch (_topTab) {
          1 => PayoutsView(api: finance),
          3 => RefundsView(api: finance),
          4 => ManualReturnsView(api: finance, initialState: _returnFilter),
          5 => ReconciliationView(api: finance, onPayments: _openPayments, onReturns: _openReturns),
          6 => PaymentModeView(api: finance, onLoaded: _setMode),
          _ => PaymentsView(api: finance, direct: _direct, initialStatus: _statusFilter),
        },
      );
    }
    if (_topTab == 1) {
      return FinancePayouts(
        api: widget.api,
        future: _payoutsFuture ??= widget.api.payouts(),
        search: _payoutSearch,
        query: _payoutQuery,
        onQuery: (v) => setState(() => _payoutQuery = v),
        onRetry: () => setState(() => _payoutsFuture = null),
      );
    }
    if (all == null) {
      if (_loading) {
        return _topTab == 2 ? const Center(child: CircularProgressIndicator()) : _skeletons();
      }
      if (_error != null) return _errorBody(s);
    }
    if (_topTab == 2) return FinanceReports(api: widget.api, items: all ?? const [], direct: _direct);
    return _listBody(s, all ?? const [], visible);
  }

  Widget _skeletons() => ListView(
    padding: const EdgeInsets.all(ZSpace.md),
    children: List.filled(
      3,
      const Padding(padding: EdgeInsets.only(bottom: ZSpace.md), child: ZSkeleton(height: 64)),
    ),
  );

  Widget _errorBody(Strings s) {
    final e = _error;
    if (e is ControlApiException && e.forbidden) {
      return AccessDeniedScreen(
        key: const Key('forbidden'),
        onHome: widget.onGoHome,
        onSettings: widget.onGoSettings,
      );
    }
    return ZErrorState(
      key: const Key('fin-error'),
      title: s['dirFailed'],
      message: s['dirFailed'],
      retryLabel: s['retry'],
      onRetry: _load,
    );
  }

  Widget _chip(String key, String label, bool selected, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(right: ZSpace.xs),
      child: ChoiceChip(
        key: Key(key),
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
      ),
    );
  }

  Widget _listBody(
    Strings s,
    List<ControlPayment> all,
    List<ControlPayment> visible,
  ) {
    // List-based sums: the ledger totals only count settled (completed) orders, so
    // a paid-but-not-yet-completed payment would otherwise read as 0 next to its row.
    final paid = all
        .where(isCaptured)
        .fold<int>(0, (a, p) => a + p.amountTenge);
    final refunds = all.fold<int>(0, (a, p) => a + p.refundedTenge);
    // Single scroll surface: at 320dp/200% the fixed header blocks plus the list
    // would overflow a Column; KPI/search/chips scroll away with the rows.
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        key: const Key('fin-scroll'),
        padding: EdgeInsets.zero,
        children: [
          KpiStrip(
            padding: const EdgeInsets.fromLTRB(
              ZSpace.md,
              ZSpace.sm,
              ZSpace.md,
              0,
            ),
            children: [
              financeKpi(
                context,
                'kpi-fin-total',
                s['finTotal'],
                '${all.length}',
                Icons.account_balance_wallet_outlined,
                const Color(0xFF7939E4),
              ),
              financeKpi(
                context,
                'kpi-fin-sum',
                s['finPaidIn'],
                formatTenge(paid),
                Icons.payments_outlined,
                const Color(0xFF7939E4),
              ),
              financeKpi(
                context,
                'kpi-fin-refunds',
                s['finRefundsSum'],
                formatTenge(refunds),
                Icons.money_off_outlined,
                const Color(0xFFF59E0B),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              ZSpace.md,
              ZSpace.sm,
              ZSpace.md,
              0,
            ),
            child: TextField(
              key: const Key('fin-search'),
              controller: _search,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: s['finSearchHint'],
                prefixIcon: const Icon(Icons.search),
                isDense: true,
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(
              ZSpace.md,
              ZSpace.xs,
              ZSpace.md,
              ZSpace.sm,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _chip(
                  'fin-seg-all',
                  s['finSegAll'],
                  _segment == 0,
                  () => setState(() => _segment = 0),
                ),
                _chip(
                  'fin-seg-refunds',
                  s['finSegRefunds'],
                  _segment == 1,
                  () => setState(() => _segment = 1),
                ),
                _chip(
                  'fin-seg-failed',
                  s['finSegFailed'],
                  _segment == 2,
                  () => setState(() => _segment = 2),
                ),
              ],
            ),
          ),
          if (visible.isEmpty)
            SizedBox(
              height: 320,
              child: ZEmptyState(
                key: const Key('fin-empty'),
                title: s['finEmpty'],
              ),
            )
          else
            FinancePayments(
              items: visible,
              onDetails: (p) => showPaymentDetails(context, widget.api, s, p),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              ZSpace.md,
              0,
              ZSpace.md,
              ZSpace.sm,
            ),
            child: Text(
              '${s['ordersShown']}: ${visible.length}. ${s['finListNote']}',
              key: const Key('fin-shown'),
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: ZangarColors.of(context).muted),
            ),
          ),
        ],
      ),
    );
  }
}
