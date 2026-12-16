import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_api.dart';
import 'access_denied_screen.dart';
import 'strings.dart';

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
  Object? _error;
  bool _loading = true;
  String _query = '';
  int _segment = 0; // 0 all, 1 refunds, 2 failures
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
      final items = await widget.api.payments();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  static String _money(int v) {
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
              Flexible(child: Text(value, style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600), textAlign: TextAlign.end)),
            ],
          ),
        );
    String kindLabel(String kind) => switch (kind) {
          'partner_payable' => s['payKindPartner'],
          'platform_commission' => s['payKindCommission'],
          'partner_clawback' => s['payKindClawback'],
          _ => kind,
        };
    await showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(s['finDetails']),
        content: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  p.orderNumber.isNotEmpty ? '${p.orderNumber} · ${p.serviceTitle}' : p.serviceTitle,
                  style: t.titleMedium,
                ),
                const SizedBox(height: ZSpace.xs),
                Align(
                  alignment: Alignment.centerLeft,
                  child: ZStatusBadge(kind: _statusKind(p.status), label: paymentStatusLabel(s, p.status)),
                ),
                const SizedBox(height: ZSpace.sm),
                fact(s['finThAmount'], _money(p.amountTenge)),
                fact(s['finThCommission'], _money(p.commissionTenge)),
                fact(s['payRefunded'], _money(p.refundedTenge)),
                fact(s['payProvider'], p.provider),
                fact(s['spThCompany'], p.partnerName),
                if (p.createdAt != null) fact(s['catThCreated'], formatWhen(s.lang, p.createdAt!)),
                const Divider(height: 18),
                FutureBuilder<OrderSettlement>(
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
                                  Flexible(child: Text(_money(e.amountTenge), style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600), textAlign: TextAlign.end)),
                                ],
                              ),
                            ),
                        ],
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(s['close'])),
        ],
      ),
    );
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
                IconButton(
                  key: const Key('fin-refresh'),
                  tooltip: s['refresh'],
                  onPressed: _loading ? null : _load,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading && all == null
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

  Widget _errorBody(Strings s) {
    final e = _error;
    if (e != null && e.toString().contains('403')) {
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
    final sum = all.fold<int>(0, (a, p) => a + p.amountTenge);
    final refunds = all.fold<int>(0, (a, p) => a + p.refundedTenge);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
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
        Expanded(
          child: visible.isEmpty
              ? ZEmptyState(key: const Key('fin-empty'), title: s['finEmpty'])
              : RefreshIndicator(
                  onRefresh: _load,
                  child: LayoutBuilder(
                    builder: (context, bounds) {
                      final wide = bounds.maxWidth >= 700 && MediaQuery.textScalerOf(context).scale(16) <= 20;
                      return wide ? _table(s, visible) : _cards(s, visible);
                    },
                  ),
                ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.sm),
          child: Text('${s['ordersShown']}: ${visible.length}', key: const Key('fin-shown'), style: Theme.of(context).textTheme.bodySmall),
        ),
      ],
    );
  }

  Widget _cards(Strings s, List<ControlPayment> items) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return ListView.separated(
      key: const Key('fin-list'),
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

  Widget _table(Strings s, List<ControlPayment> items) {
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
