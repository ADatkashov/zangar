import 'commercial.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_api.dart';
import '../disputes/models.dart' show ControlApiException;
import 'access_denied_screen.dart';
import 'strings.dart';
import 'export_csv.dart' if (dart.library.js_interop) 'export_csv_web.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

/// Finance section (slots 061-063): the control payments list over payment intents
/// (amounts/status/provider from the server ledger, never the consumer identity),
/// with refunds/failures segments and a payment-details dialog backed by the
/// existing settlement read. Not faked: payouts (no payout entity in the MVP
/// contract, slots 064-065), CSV/PDF export (066), client name/phone, receipts.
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
  Map<String,int> _totals = const {};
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

  static String _money(int? v) {
    if (v == null) return "—";
    final digits = v.abs().toString();
    final buf = StringBuffer(v < 0 ? '-' : '');
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buf.write(' ');
      buf.write(digits[i]);
    }
    return '$buf ₸';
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

  ZStatusKind _statusKind(String status) => switch (status) {
        'succeeded' => ZStatusKind.success,
        'failed' || 'cancelled' => ZStatusKind.declined,
        'refunded' || 'partially_refunded' => ZStatusKind.pending,
        _ => ZStatusKind.confirmed,
      };

  Future<void> _showDetails(Strings s, ControlPayment p) async {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    Widget fact(String label, String value) => Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            children: [
              Expanded(child: Text(label, style: t.bodyMedium?.copyWith(color: z.muted))),
              Flexible(fit: FlexFit.tight, child: Text(value, style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600), textAlign: TextAlign.end)),
            ],
          ),
        );
    String kindLabel(String kind) => switch (kind) {
          'partner_payable' => s['payKindPartner'],
          'platform_commission' => s['payKindCommission'],
          'commission_reversal' => '− ${s['payKindCommission']}',
          'partner_clawback' => s['payKindClawback'],
          _ => kind,
        };
    Widget card(Widget child) => ZCard(child: child);
    final summary = card(Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            ZStatusBadge(kind: _statusKind(p.status), label: paymentStatusLabel(s, p.status)),
            const SizedBox(width: ZSpace.sm),
            if (p.createdAt != null)
              Expanded(
                child: Text(
                  formatWhen(s.lang, p.createdAt!),
                  style: t.bodyMedium?.copyWith(color: z.muted),
                  textAlign: TextAlign.end,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
        ),
        const SizedBox(height: ZSpace.sm),
        Text(_money(p.amountTenge), style: t.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: ZSpace.xs),
        SelectableText(p.intentId, style: t.bodySmall?.copyWith(color: z.muted)),
        const SizedBox(height: ZSpace.sm),
        fact(s['finThCommission'], _money(p.commissionTenge)),
        fact(s['payRefunded'], _money(p.refundedTenge)),
        fact(s['payProvider'], p.provider),
        Text(s['finLedgerNotice'], style: t.bodySmall?.copyWith(color: z.muted)),
      ],
    ));
    final order = card(Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(s['ordersThNumber'], style: t.titleMedium),
        const SizedBox(height: ZSpace.sm),
        if (p.orderNumber.isNotEmpty) Text(p.orderNumber, style: t.titleMedium?.copyWith(color: Theme.of(context).colorScheme.primary)),
        Text(p.serviceTitle, style: t.bodyLarge),
        const SizedBox(height: ZSpace.sm),
        fact(s['spThCompany'], p.partnerName),
        fact(s['finThAmount'], _money(p.amountTenge)),
      ],
    ));
    final history = card(FutureBuilder<OrderSettlement>(
      key: Key('fin-settlement-${p.intentId}'),
      future: widget.api.settlement(p.intentId),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return const ZSkeleton(height: 64);
        final st = snapshot.data;
        if (snapshot.hasError || st == null) {
          return Text(s['dirFailed'], key: const Key('fin-settlement-error'), style: t.bodyMedium?.copyWith(color: z.muted));
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            fact(s['payPartnerPayable'], _money(st.partnerPayableTenge)),
            fact(s['payPlatform'], _money(st.platformCommissionTenge)),
            if (st.entries.isNotEmpty) ...[
              const SizedBox(height: ZSpace.sm),
              Text(s['payEntries'], style: t.titleSmall),
              const SizedBox(height: ZSpace.xs),
              for (final e in st.entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          e.createdAt == null ? kindLabel(e.kind) : '${kindLabel(e.kind)} · ${formatWhen(s.lang, e.createdAt!)}',
                          style: t.bodyMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Flexible(fit: FlexFit.tight, child: Text(_money(e.amountTenge), style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600), textAlign: TextAlign.end)),
                    ],
                  ),
                ),
            ],
          ],
        );
      },
    ));
    await Navigator.of(context).push<void>(MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(ZSpace.sm, ZSpace.xs, ZSpace.md, 0),
                child: Row(
                  children: [
                    IconButton(
                      key: const Key('fin-details-back'),
                      icon: const Icon(Icons.arrow_back),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    Expanded(child: Text(s['finDetails'], style: t.titleLarge)),
                  ],
                ),
              ),
              Expanded(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 980),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(ZSpace.md),
                      child: LayoutBuilder(
                        builder: (context, c) {
                          if (c.maxWidth < 720) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [summary, const SizedBox(height: ZSpace.md), order, const SizedBox(height: ZSpace.md), history],
                            );
                          }
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: summary),
                                  const SizedBox(width: ZSpace.md),
                                  Expanded(child: order),
                                ],
                              ),
                              const SizedBox(height: ZSpace.md),
                              history,
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final all = _items;
    final visible = [for (final p in all ?? const <ControlPayment>[]) if (_inSegment(p) && _matches(p)) p];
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
                      Text(s['tabFinance'], maxLines: 1, overflow: TextOverflow.ellipsis, style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                      Text(s['finSubtitle'], maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodyMedium?.copyWith(color: z.muted)),
                    ],
                  ),
                ),
                if (_topTab == 0)
                  IconButton(
                    key: const Key('fin-export'),
                    tooltip: s['finExport'],
                    onPressed: (_loading || all == null) ? null : () => _showExport(s, visible),
                    icon: const Icon(Icons.download_outlined),
                  ),
                IconButton(
                  key: const Key('fin-refresh'),
                  tooltip: s['refresh'],
                  onPressed: _loading && _topTab == 0
                      ? null
                      : () => _topTab == 1
                          ? setState(() => _payoutsFuture = null)
                          : _load(),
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
                  _topTabWidget('fin-rules', commercialTitle(context), false, () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CommercialPage(api: widget.api as HttpControlOrdersApi)))),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _topTab == 1
                ? _payoutsBody(s)
                : _loading && all == null
                ? ListView(
                    padding: const EdgeInsets.all(ZSpace.md),
                    children: [
                      for (var i = 0; i < 3; i++)
                        const Padding(padding: EdgeInsets.only(bottom: ZSpace.md), child: ZSkeleton(height: 64)),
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

  /// Partner payouts (slots 064-065): simulated settlement accruals per partner
  /// from the ledger — never presented as paid-out transfers.
  Widget _payoutsBody(Strings s) {
    final t = Theme.of(context).textTheme;
    _payoutsFuture ??= widget.api.payouts();
    return FutureBuilder<List<ControlPayout>>(
      key: const Key('fin-payouts-future'),
      future: _payoutsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return ListView(
            padding: const EdgeInsets.all(ZSpace.md),
            children: const [
              Padding(padding: EdgeInsets.only(bottom: ZSpace.md), child: ZSkeleton(key: Key('fin-payouts-loading'), height: 64)),
            ],
          );
        }
        if (snapshot.hasError) {
          return ZStateView(
            key: const Key('fin-payouts-failed'),
            icon: Icons.cloud_off_outlined,
            title: s['dirFailed'],
            actionLabel: s['retry'],
            onAction: () => setState(() => _payoutsFuture = null),
          );
        }
        final q = _payoutQuery.trim().toLowerCase();
        final all = snapshot.data ?? const <ControlPayout>[];
        final visible = [for (final p in all) if (q.isEmpty || p.partnerName.toLowerCase().contains(q)) p];
        if (all.isEmpty) {
          return ZEmptyState(key: const Key('fin-payouts-empty'), title: s['finPayoutsEmpty']);
        }
        final net = all.fold<int>(0, (a, p) => a + p.netTenge);
        final clawback = all.fold<int>(0, (a, p) => a + p.clawbackTenge);
        return ListView(
          key: const Key('fin-payouts-scroll'),
          padding: EdgeInsets.zero,
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
              child: Row(
                children: [
                  _kpi('kpi-pay-partners', s['bizCompanies'], '${all.length}', Icons.business_outlined, const Color(0xFF7939E4)),
                  _kpi('kpi-pay-net', s['finNet'], _money(net), Icons.payments_outlined, const Color(0xFF7939E4)),
                  _kpi('kpi-pay-clawback', s['finClawback'], _money(clawback), Icons.money_off_outlined, const Color(0xFFF59E0B)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, ZSpace.sm),
              child: TextField(
                key: const Key('pay-search'),
                controller: _payoutSearch,
                onChanged: (v) => setState(() => _payoutQuery = v),
                decoration: InputDecoration(hintText: s['finSearchHint'], prefixIcon: const Icon(Icons.search), isDense: true),
              ),
            ),
            if (visible.isEmpty)
              SizedBox(
                height: 320,
                child: ZEmptyState(key: const Key('fin-payouts-empty'), title: s['finPayoutsEmpty']),
              )
            else
              LayoutBuilder(
                builder: (context, bounds) {
                  final wide = bounds.maxWidth >= 700 && MediaQuery.textScalerOf(context).scale(16) <= 20;
                  return wide ? _payoutsTable(s, visible, shrinkWrap: true) : _payoutsCards(s, visible, shrinkWrap: true);
                },
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.sm),
              child: Text('${s['ordersShown']}: ${visible.length}', key: const Key('fin-payouts-shown'), style: t.bodySmall),
            ),
          ],
        );
      },
    );
  }

  Widget _payoutsCards(Strings s, List<ControlPayout> items, {bool shrinkWrap = false}) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return ListView.separated(
      key: const Key('fin-payouts-list'),
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: const EdgeInsets.all(ZSpace.md),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: ZSpace.md),
      itemBuilder: (context, i) {
        final p = items[i];
        return ZCard(
          key: Key('payout-${p.partnerId}'),
          onTap: () => _showPayoutLegs(s, p),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.partnerName, style: t.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                        Text(
                          '${s['finPayable']}: ${_money(p.payableTenge)} · ${s['finClawback']}: ${_money(p.clawbackTenge)}',
                          style: t.bodySmall?.copyWith(color: z.muted),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: ZSpace.sm),
                  Flexible(child: Text(_money(p.netTenge), style: t.titleSmall?.copyWith(fontWeight: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis)),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _payoutsTable(Strings s, List<ControlPayout> items, {bool shrinkWrap = false}) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    Widget head(String text, int flex) => Expanded(
          flex: flex,
          child: Text(text, style: theme.textTheme.bodySmall?.copyWith(color: colors.muted, fontWeight: FontWeight.w600)),
        );
    Widget cell(String text, int flex, {FontWeight? weight}) => Expanded(
          flex: flex,
          child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: weight)),
        );
    return ListView(
      key: const Key('fin-payouts-table'),
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm, vertical: ZSpace.sm),
          child: Row(
            children: [
              head(s['spThCompany'], 30),
              head(s['finPayable'], 20),
              head(s['finClawback'], 20),
              head(s['finNet'], 16),
              head(s['finLegs'], 8),
            ],
          ),
        ),
        const Divider(height: 1),
        for (final p in items)
          InkWell(
            key: Key('payout-${p.partnerId}'),
            onTap: () => _showPayoutLegs(s, p),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm, vertical: 10),
              child: Row(
                children: [
                  cell(p.partnerName, 30, weight: FontWeight.w600),
                  cell(_money(p.payableTenge), 20),
                  cell(_money(p.clawbackTenge), 20),
                  cell(_money(p.netTenge), 16, weight: FontWeight.w800),
                  cell('${p.legs}', 8),
                ],
              ),
            ),
          ),
        const Divider(height: 1),
      ],
    );
  }

  Future<void> _showPayoutLegs(Strings s, ControlPayout p) =>
      showPartnerAccrual(context, widget.api, p.partnerId, initial: p);

  static String _csvField(Object? v) {
    final raw = '${v ?? ''}';
    // Treat untrusted names as spreadsheet text, including after leading spaces.
    final unsafe = v is String && (RegExp(r'^[=+@\-＝＋－＠]').hasMatch(raw.trimLeft()) ||
        raw.startsWith('\t') || raw.startsWith('\r') || raw.startsWith('\n'));
    final text = unsafe ? "'$raw" : raw;
    return RegExp(r'[,"\r\n;]').hasMatch(text) ? '"${text.replaceAll('"', '""')}"' : text;
  }

  /// CSV of the current payments selection (slot 066): generated from the loaded
  /// list on-device; the sample cap applies and is stated in the dialog.
  Future<void> _showExport(Strings s, List<ControlPayment> rows) async {
    final header = ['intentId', 'createdAt', 'orderNumber', 'service', 'partner', 'status', 'provider', 'amountTenge', 'commissionTenge', 'refundedTenge', 'currency'];
    final csv = StringBuffer(header.join(','));
    for (final p in rows) {
      csv.write('\r\n');
      csv.write([
        p.intentId,
        p.createdAt?.toIso8601String() ?? '',
        p.orderNumber,
        p.serviceTitle,
        p.partnerName,
        p.status,
        p.provider,
        p.amountTenge,
        p.commissionTenge,
        p.refundedTenge,
        p.currency,
      ].map(_csvField).join(','));
    }
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(s['finExportTitle']),
        content: SizedBox(
          width: 560,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('${s['finExportNote']} · ${rows.length}', style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: ZSpace.sm),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 320),
                child: SingleChildScrollView(
                  child: SelectableText(
                    csv.toString(),
                    key: const Key('fin-export-text'),
                    style: const TextStyle(fontSize: 11, fontFeatures: [FontFeature.tabularFigures()]),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          FilledButton.icon(
            key: const Key('fin-export-save'),
            icon: Icon(kIsWeb ? Icons.download_outlined : Icons.copy),
            label: Text(kIsWeb ? s['finExport'] : MaterialLocalizations.of(context).copyButtonLabel),
            onPressed: rows.isEmpty ? null : () async {
              final dialog = Navigator.of(context);
              final route = ModalRoute.of(context);
              try {
                await exportCsv(csv.toString());
                if (context.mounted && route?.isCurrent == true) dialog.pop();
              } catch (_) {
                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['dirFailed'])));
              }
            },
          ),
          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(s['close'])),
        ],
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

  Widget _kpi(String key, String label, String value, IconData icon, Color tint) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: ZSpace.md),
      child: SizedBox(
        width: 230,
        child: ZCard(
          key: Key(key),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(color: tint.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, size: 21, color: tint),
              ),
              const SizedBox(width: ZSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: t.bodySmall?.copyWith(color: z.muted), maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text(value, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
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
              _kpi('kpi-fin-total', s['finTotal'], '${all.length}', Icons.account_balance_wallet_outlined, const Color(0xFF7939E4)),
              _kpi('kpi-fin-sum', s['finSum'], _money(sum), Icons.payments_outlined, const Color(0xFF7939E4)),
              _kpi('kpi-fin-refunds', s['finRefundsSum'], _money(refunds), Icons.money_off_outlined, const Color(0xFFF59E0B)),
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
          LayoutBuilder(
            builder: (context, bounds) {
              final wide = bounds.maxWidth >= 700 && MediaQuery.textScalerOf(context).scale(16) <= 20;
              return wide ? _table(s, visible, shrinkWrap: true) : _cards(s, visible, shrinkWrap: true);
            },
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.sm),
          child: Text('${s['ordersShown']}: ${visible.length}', key: const Key('fin-shown'), style: Theme.of(context).textTheme.bodySmall),
        ),
        ],
      ),
    );
  }

  Widget _cards(Strings s, List<ControlPayment> items, {bool shrinkWrap = false}) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return ListView.separated(
      key: const Key('fin-list'),
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: const EdgeInsets.all(ZSpace.md),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: ZSpace.md),
      itemBuilder: (context, i) {
        final p = items[i];
        return ZCard(
          key: Key('payment-${p.intentId}'),
          onTap: () => _showDetails(s, p),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: const Color(0xFF7939E4).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.payments_outlined, size: 21, color: Color(0xFF7939E4)),
                  ),
                  const SizedBox(width: ZSpace.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          p.orderNumber.isNotEmpty ? '${p.orderNumber} · ${p.serviceTitle}' : p.serviceTitle,
                          style: t.titleSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          p.partnerName,
                          style: t.bodySmall?.copyWith(color: z.muted),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: ZSpace.sm),
                  Flexible(child: Text(_money(p.amountTenge), style: t.titleSmall?.copyWith(fontWeight: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis)),
                ],
              ),
              const SizedBox(height: ZSpace.xs),
              Align(
                alignment: Alignment.centerRight,
                child: ZStatusBadge(kind: _statusKind(p.status), label: paymentStatusLabel(s, p.status)),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _table(Strings s, List<ControlPayment> items, {bool shrinkWrap = false}) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    Widget head(String text, int flex) => Expanded(
          flex: flex,
          child: Text(text, style: theme.textTheme.bodySmall?.copyWith(color: colors.muted, fontWeight: FontWeight.w600)),
        );
    Widget cell(String text, int flex, {FontWeight? weight}) => Expanded(
          flex: flex,
          child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: weight)),
        );
    return ListView(
      key: const Key('fin-table'),
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm, vertical: ZSpace.sm),
          child: Row(
            children: [
              head(s['catThCreated'], 18),
              head(s['ordersThNumber'], 14),
              head(s['catThService'], 26),
              head(s['spThCompany'], 18),
              head(s['finThAmount'], 14),
              head(s['finThCommission'], 12),
              head(s['catThStatus'], 16),
            ],
          ),
        ),
        const Divider(height: 1),
        for (final p in items)
          InkWell(
            key: Key('payment-${p.intentId}'),
            onTap: () => _showDetails(s, p),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm, vertical: 10),
              child: Row(
                children: [
                  cell(p.createdAt == null ? '—' : formatWhen(s.lang, p.createdAt!), 18),
                  cell(p.orderNumber.isEmpty ? '—' : p.orderNumber, 14, weight: FontWeight.w600),
                  cell(p.serviceTitle, 26),
                  cell(p.partnerName, 18),
                  cell(_money(p.amountTenge), 14, weight: FontWeight.w600),
                  cell(_money(p.commissionTenge), 12),
                  Expanded(
                    flex: 16,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: ZStatusBadge(kind: _statusKind(p.status), label: paymentStatusLabel(s, p.status)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        const Divider(height: 1),
      ],
    );
  }
}


Future<void> showPartnerAccrual(BuildContext context, ControlOrdersApi api, String id, {ControlPayout? initial}) {
  final s = Strings.of(context);
  return showDialog<void>(
    context: context,
    builder: (dialog) => AlertDialog(
      scrollable: true,
      title: Text(s['finPayoutDetails']),
      insetPadding: const EdgeInsets.all(16),
      content: SizedBox(width: 920, child: _Accrual(api, id, initial)),
      actions: [TextButton(onPressed: () => Navigator.of(dialog).pop(), child: Text(s['close']))],
    ),
  );
}

class _Accrual extends StatefulWidget {
  const _Accrual(this.api, this.id, this.initial);
  final ControlOrdersApi api;
  final String id;
  final ControlPayout? initial;
  @override
  State<_Accrual> createState() => _AccrualState();
}

class _AccrualState extends State<_Accrual> {
  Future<ControlPayout?>? summary;
  Future<List<PayoutLeg>>? legs;

  Widget failed(Strings s) => Column(mainAxisSize: MainAxisSize.min, children: [
    Text(s['dirFailed'], key: const Key('fin-legs-error')),
    TextButton(onPressed: () => setState(() {summary = null; legs = null;}), child: Text(s['retry'])),
  ]);

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final initial = widget.initial;
    if (initial != null) return details(s, initial);
    return FutureBuilder<ControlPayout?>(
      future: summary ??= (widget.api as PartnerAccrualApi).accrual(widget.id),
      builder: (context, result) {
        if (result.connectionState != ConnectionState.done) return const ZSkeleton(height: 64);
        if (result.hasError) return failed(s);
        final p = result.data;
        if (p == null) return Text(s['finPayoutsEmpty']);
        if (p.partnerId != widget.id) return failed(s);
        return details(s, p);
      },
    );
  }

  Widget details(Strings s, ControlPayout p) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    Widget fact(String label, String value) => Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            children: [
              Expanded(child: Text(label, style: t.bodyMedium?.copyWith(color: z.muted))),
              Flexible(child: Text(value, style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600), textAlign: TextAlign.end)),
            ],
          ),
        );
    String kindLabel(String kind) => switch (kind) {
          'partner_payable' => s['payKindPartner'],
          'partner_clawback' => s['payKindClawback'],
          _ => kind,
        };
    final summaryCard = ZCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Icon(Icons.account_balance_outlined, color: Theme.of(context).colorScheme.primary),
      Text(p.partnerName, style: t.titleMedium),
      Text(_FinanceScreenState._money(p.netTenge), style: t.headlineSmall),
      Text(s['finLedgerNotice'], style: t.bodySmall),
    ]));
    final breakdown = ZCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(s['finBreakdown'], style: t.titleMedium),
      const SizedBox(height: ZSpace.sm),
      fact(s['finPayable'], _FinanceScreenState._money(p.payableTenge)),
      fact(s['finClawback'], _FinanceScreenState._money(p.clawbackTenge)),
      const Divider(),
      fact(s['finNet'], _FinanceScreenState._money(p.netTenge)),
    ]));
    final wide = MediaQuery.sizeOf(context).width >= 880 && MediaQuery.textScalerOf(context).scale(14) < 20;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (wide) Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: summaryCard), const SizedBox(width: ZSpace.md), Expanded(child: breakdown),
      ]) else ...[summaryCard, const SizedBox(height: ZSpace.md), breakdown],
      const SizedBox(height: ZSpace.md),
      ZCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('${s['finLegs']} (${p.legs})', style: t.titleMedium),
        const Divider(),
                FutureBuilder<List<PayoutLeg>>(
                  key: Key('fin-legs-${p.partnerId}'),
                  future: legs ??= widget.api.payoutLegs(p.partnerId),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) return const ZSkeleton(height: 64);
                    final l = MaterialLocalizations.of(context);
                    final entries = snapshot.data;
                    if (snapshot.hasError || entries == null) {
                      return failed(s);
                    }
                    if (entries.isEmpty) {
                      return Text(s['finPayoutsEmpty'], key: const Key('fin-legs-empty'), style: t.bodyMedium?.copyWith(color: z.muted));
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (entries.length < p.legs) Text(l.pageRowsInfoTitle(1, entries.length, p.legs, false)),
                        for (final leg in entries)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    leg.orderNumber.isEmpty ? kindLabel(leg.kind) : '${kindLabel(leg.kind)} · ${leg.orderNumber}',
                                    style: t.bodyMedium,

                                  ),
                                ),
                                if (wide && leg.createdAt != null) Expanded(child: Text(l.formatShortDate(leg.createdAt!.toLocal()), style: t.bodyMedium)),
                                Flexible(child: Text(_FinanceScreenState._money(leg.amountTenge), style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600), textAlign: TextAlign.end)),
                              ],
                            ),
                          ),
                      ],
                    );
                  },
                ),
      ])),
    ]);
  }
}
