import 'commercial.dart';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_api.dart';
import '../disputes/models.dart' show ControlApiException;
import 'access_denied_screen.dart';
import 'strings.dart';


import 'finance_display.dart';
import 'payment_details.dart';
import 'payment_export.dart';
import 'finance_payouts.dart';
import 'finance_payments.dart';
export 'partner_accrual.dart' show showPartnerAccrual;

/// Finance section (slots 061-063): the control payments list over payment intents
/// (amounts/status/provider from the server ledger, never the consumer identity),
/// with refunds/failures segments and a payment-details dialog backed by the
/// existing settlement read. Partner accruals are not completed transfers.
class FinanceScreen extends StatefulWidget {
  const FinanceScreen({super.key, required this.api, this.onGoHome, this.onGoSettings});
  final ControlOrdersApi api;
  final VoidCallback? onGoHome;
  final VoidCallback? onGoSettings;

  @override
  State<FinanceScreen> createState() => _FinanceScreenState();
}

class _FinanceScreenState extends State<FinanceScreen> {
  List<ControlPayment>? _items;
  Map<String, int> _totals = const {};
  Object? _error;
  bool _loading = true;
  String _query = '';
  int _segment = 0; // 0 all, 1 refunds, 2 failures
  int _topTab = 0; // 0 payments, 1 payouts
  Future<List<ControlPayout>>? _payoutsFuture;
  String _payoutQuery = '';
  final _search = TextEditingController();
  final _payoutSearch = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    _payoutSearch.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await widget.api.payments();
      final totals = await readTotals(widget.api);
      if (!mounted) return;
      setState(() {
        _items = items;
        _totals = totals;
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
    1 => p.hasRefund || p.status == 'refunded' || p.status == 'partially_refunded',
    2 => p.status == 'failed' || p.status == 'cancelled',
    _ => true,
  };

  bool _matches(ControlPayment p) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return '${p.orderNumber} ${p.serviceTitle} ${p.partnerName} ${p.intentId}'.toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final all = _items;
    final visible = [
      for (final p in all ?? const <ControlPayment>[])
        if (_inSegment(p) && _matches(p)) p,
    ];
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s['tabFinance'],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        s['finSubtitle'],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.bodyMedium?.copyWith(color: z.muted),
                      ),
                    ],
                  ),
                ),
                if (_topTab == 0)
                  IconButton(
                    key: const Key('fin-export'),
                    tooltip: s['finExport'],
                    onPressed: (_loading || all == null) ? null : () => showPaymentExport(context, s, visible),
                    icon: const Icon(Icons.download_outlined),
                  ),
                IconButton(
                  key: const Key('fin-refresh'),
                  tooltip: s['refresh'],
                  onPressed: _loading && _topTab == 0
                      ? null
                      : () => _topTab == 1 ? setState(() => _payoutsFuture = null) : _load(),
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: ZSpace.md),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _topTabWidget('fin-tab-payments', s['finTabPayments'], _topTab == 0, () => setState(() => _topTab = 0)),
                _topTabWidget('fin-tab-payouts', s['finTabPayouts'], _topTab == 1, () => setState(() => _topTab = 1)),
                if (widget.api is HttpControlOrdersApi)
                  _topTabWidget(
                    'fin-rules',
                    commercialTitle(context),
                    false,
                    () => Navigator.of(context)
                        .push(MaterialPageRoute<void>(builder: (_) => CommercialPage(api: widget.api as HttpControlOrdersApi))),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _topTab == 1
                ? FinancePayouts(
                    api: widget.api,
                    future: _payoutsFuture ??= widget.api.payouts(),
                    search: _payoutSearch,
                    query: _payoutQuery,
                    onQuery: (v) => setState(() => _payoutQuery = v),
                    onRetry: () => setState(() => _payoutsFuture = null),
                  )
                : _loading && all == null
                ? ListView(
                    padding: const EdgeInsets.all(ZSpace.md),
                    children: [
                      for (var i = 0; i < 3; i++)
                        const Padding(
                          padding: EdgeInsets.only(bottom: ZSpace.md),
                          child: ZSkeleton(height: 64),
                        ),
                    ],
                  )
                : (_error != null && all == null)
                ? _errorBody(s)
                : _listBody(s, all ?? const [], visible),
          ),
        ],
      ),
    );
  }

  Widget _topTabWidget(String key, String label, bool selected, VoidCallback onTap) {
    final t = Theme.of(context).textTheme;
    const violet = Color(0xFF7939E4);
    return InkWell(
      key: Key(key),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm, vertical: 10),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: selected ? violet : Colors.transparent, width: 2)),
        ),
        child: Text(
          label,
          style: t.titleSmall?.copyWith(
            color: selected ? violet : ZangarColors.of(context).muted,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _errorBody(Strings s) {
    final e = _error;
    if (e is ControlApiException && e.forbidden) {
      return AccessDeniedScreen(key: const Key('forbidden'), onHome: widget.onGoHome, onSettings: widget.onGoSettings);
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
      child: ChoiceChip(key: Key(key), label: Text(label), selected: selected, onSelected: (_) => onTap()),
    );
  }

  Widget _listBody(Strings s, List<ControlPayment> all, List<ControlPayment> visible) {
    final sum = _totals['gmvTenge'];
    final refunds = _totals['refundsTenge'];
    // Single scroll surface: at 320dp/200% the fixed header blocks plus the list
    // would overflow a Column; KPI/search/chips scroll away with the rows.
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        key: const Key('fin-scroll'),
        padding: EdgeInsets.zero,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
            child: Row(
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
                  s['finSum'],
                  financeMoney(sum),
                  Icons.payments_outlined,
                  const Color(0xFF7939E4),
                ),
                financeKpi(
                  context,
                  'kpi-fin-refunds',
                  s['finRefundsSum'],
                  financeMoney(refunds),
                  Icons.money_off_outlined,
                  const Color(0xFFF59E0B),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
            child: TextField(
              key: const Key('fin-search'),
              controller: _search,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(hintText: s['finSearchHint'], prefixIcon: const Icon(Icons.search), isDense: true),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.xs, ZSpace.md, ZSpace.sm),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _chip('fin-seg-all', s['finSegAll'], _segment == 0, () => setState(() => _segment = 0)),
                _chip('fin-seg-refunds', s['finSegRefunds'], _segment == 1, () => setState(() => _segment = 1)),
                _chip('fin-seg-failed', s['finSegFailed'], _segment == 2, () => setState(() => _segment = 2)),
              ],
            ),
          ),
          if (visible.isEmpty)
            SizedBox(
              height: 320,
              child: ZEmptyState(key: const Key('fin-empty'), title: s['finEmpty']),
            )
          else
            FinancePayments(items: visible, onDetails: (p) => showPaymentDetails(context, widget.api, s, p)),
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.sm),
            child: Text(
              '${s['ordersShown']}: ${visible.length}',
              key: const Key('fin-shown'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}
