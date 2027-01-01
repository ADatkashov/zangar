import 'package:flutter/services.dart';
import 'package:zangar_realtime/zangar_realtime.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../admin/access.dart';
import '../../admin/access_scope.dart';
import '../../finance/finance_api.dart';
import '../amount_format.dart';
import '../finance_display.dart';
import '../localization/loc.dart';
import '../strings.dart';
import '../wired/failure.dart';
import 'ops_parts.dart';
import 'refund_dialog.dart';
import 'return_action_dialog.dart';
import '../control_palette.dart';
import '../../realtime/live.dart';

/// Payment card (slot 062, ref 031). No client name/phone, payment method, payment-system id, client IP or PDF receipt:
/// the contract has none of them. The refund is shown only with FINANCE_WRITE and a refundable remainder.
class PaymentCardScreen extends StatefulWidget {
  const PaymentCardScreen({
    super.key,
    required this.api,
    required this.intentId,
  });
  final FinanceApi api;
  final String intentId;

  @override
  State<PaymentCardScreen> createState() => _PaymentCardScreenState();
}

class _PaymentCardScreenState extends State<PaymentCardScreen> {
  FinancePaymentDetail? _detail;
  Object? _error;

  /// A refund whose answer never arrived: reopening the dialog must reuse its key and payload.
  late final _pending = RefundAttempt.forIntent(widget.intentId);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final d = await widget.api.payment(widget.intentId);
      if (mounted) setState(() => _detail = d);
    } on Object catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _refund(FinancePaymentDetail d) async {
    final done = await showDialog<FinancePaymentDetail>(
      context: context,
      barrierDismissible: false,
      builder: (_) => RefundDialog(
        api: widget.api,
        intentId: widget.intentId,
        refundable: d.refundableTenge,
        attempt: _pending,
        direct: d.payment.mode == 'direct',
      ),
    );
    if (!mounted) return;
    if (done == null) {
      await _load(); // an unanswered or rejected attempt: show what the server holds now
      return;
    }
    setState(() => _detail = done);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(Loc.of(context)[d.payment.mode == 'direct' ? 'pay.refundDone' : 'op.refundDone'])));
  }

  Future<void> _closeReturn(PaymentReturn item, bool confirm) async {
    final done = await showDialog<FinancePaymentDetail>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ReturnActionDialog(api: widget.api, item: item, confirm: confirm),
    );
    if (!mounted) return;
    if (done == null) {
      await _load(); // an unanswered or rejected attempt: show what the server holds now
      return;
    }
    setState(() => _detail = done);
  }

  /// Only a settled direct payment can be asked back; online refunds follow the provider's remainder.
  bool _canRefund(FinancePaymentDetail d) =>
      d.refundableTenge > 0 &&
      (d.payment.mode != 'direct' || d.payment.status == 'succeeded' || d.payment.status == 'partially_refunded');

  Future<void> _refreshLive() => silently(() => widget.api.payment(widget.intentId), (detail) {
    if (!mounted) return;
    setState(() {
      _detail = detail;
      _error = null;
    });
  });

  @override
  Widget build(BuildContext context) =>
      RealtimeRefresh(topics: LiveTopics.finance, onRefresh: _refreshLive, child: _screen(context));

  Widget _screen(BuildContext context) {
    final s = Strings.of(context);
    final l = Loc.of(context);
    final d = _detail;
    final error = _error;
    return OpsPage(
      title: s['finDetails'],
      child: error != null && d == null
          ? ZStateView(
              key: const Key('pay-error'),
              icon: Icons.error_outline,
              title: l['op.failed'],
              message: failureText(l, error),
              actionLabel: l['retry'],
              onAction: _load,
            )
          : d == null
          ? const Padding(
              padding: EdgeInsets.all(ZSpace.md),
              child: ZSkeleton(height: 160),
            )
          : ListView(
              key: const Key('pay-card'),
              padding: const EdgeInsets.all(ZSpace.md),
              children: [
                // Ref 031 order: summary | order and parties, then history | details with the refund action.
                OpsColumns(
                  children: [
                    _summary(context, s, l, d),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _order(context, s, l, d),
                        const SizedBox(height: ZSpace.md),
                        _parties(context, s, l, d),
                      ],
                    ),
                    _history(context, s, l, d),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _extra(context, s, l, d),
                        if (_canRefund(d) &&
                            AccessScope.can(context, Perm.financeWrite)) ...[
                          const SizedBox(height: ZSpace.md),
                          OutlinedButton.icon(
                            key: const Key('pay-refund'),
                            onPressed: () => _refund(d),
                            icon: const Icon(Icons.replay),
                            label: Text(l[d.payment.mode == 'direct' ? 'pay.refund' : 'op.refund']),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
                if (d.returns.isNotEmpty) ...[
                  const SizedBox(height: ZSpace.md),
                  _returns(context, s, l, d),
                ],
              ],
            ),
    );
  }

  Widget _returns(BuildContext context, Strings s, Loc l, FinancePaymentDetail d) {
    final canWrite = AccessScope.can(context, Perm.financeWrite);
    final muted = ZangarColors.of(context).muted;
    String when(DateTime t) => formatWhen(s.lang, t.toLocal());
    return OpsCard(
      key: const Key('pay-returns'),
      title: l['pay.returns'],
      children: [
        for (final r in d.returns)
          Padding(
            key: Key('pay-return-${r.id}'),
            padding: const EdgeInsets.only(bottom: ZSpace.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: ZSpace.sm,
                  runSpacing: ZSpace.xs,
                  children: [
                    Text(formatTenge(r.amountTenge), style: Theme.of(context).textTheme.titleMedium),
                    ZStatusBadge(kind: returnStateKind(r.state), label: returnStateLabel(l, r.state)),
                  ],
                ),
                if (r.reason.isNotEmpty) Text(r.reason),
                Text(
                  [
                    '${l['pay.returns.requestedBy']}: ${roleLabel(l, r.requestedByRole)}, ${when(r.createdAt)}',
                    if (r.disputeId != null) l['pay.returns.dispute'],
                    if (r.method != null) '${l['pay.returns.method']}: ${methodLabel(l, r.method!)}',
                    if (r.sentAt != null) '${l['pay.returns.sentAt']}: ${when(r.sentAt!)}',
                    if (r.closedAt != null)
                      '${l['pay.returns.closed']}: ${when(r.closedAt!)}${r.closedByRole == null ? '' : ', ${roleLabel(l, r.closedByRole!)}'}',
                    if ((r.closeNote ?? '').isNotEmpty) '${l['pay.returns.note']}: ${r.closeNote}',
                  ].join('\n'),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: muted),
                ),
                if (canWrite && (r.state == 'sent' || r.state == 'requested' || r.state == 'rejected'))
                  Padding(
                    padding: const EdgeInsets.only(top: ZSpace.xs),
                    child: Wrap(
                      spacing: ZSpace.sm,
                      runSpacing: ZSpace.xs,
                      children: [
                        // The server's own rules: close what the business reported, withdraw what it has not fulfilled.
                        if (r.state == 'sent' || r.state == 'rejected')
                          FilledButton(
                            key: Key('return-close-${r.id}'),
                            onPressed: () => _closeReturn(r, true),
                            child: Text(l['pay.ret.close']),
                          ),
                        if (r.state == 'requested' || r.state == 'rejected')
                          OutlinedButton(
                            key: Key('return-cancel-${r.id}'),
                            onPressed: () => _closeReturn(r, false),
                            child: Text(l['pay.ret.cancel']),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _summary(
    BuildContext context,
    Strings s,
    Loc l,
    FinancePaymentDetail d,
  ) {
    final p = d.payment;
    final direct = p.mode == 'direct';
    final t = Theme.of(context).textTheme;
    final muted = ZangarColors.of(context).muted;
    return ZCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: ZSpace.sm,
            runSpacing: ZSpace.xs,
            children: [
              ZStatusBadge(
                kind: paymentStatusKind(p.status),
                label: directAwareStatus(l, p.status, mode: p.mode, confirmedByRole: p.confirmedByRole),
              ),
              Text(
                formatWhen(s.lang, p.createdAt.toLocal()),
                style: t.bodyMedium?.copyWith(
                  color: ZangarColors.of(context).muted,
                ),
              ),
            ],
          ),
          const SizedBox(height: ZSpace.sm),
          Text(
            formatTenge(p.amountTenge),
            style: t.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: ZSpace.sm),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${l['op.txn']}: ${p.intentId}',
                  style: t.bodySmall,
                ),
              ),
              IconButton(
                key: const Key('pay-copy'),
                tooltip: l['op.copy'],
                icon: const Icon(Icons.copy, size: 18),
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  await Clipboard.setData(ClipboardData(text: p.intentId));
                  messenger.showSnackBar(
                    SnackBar(content: Text(l['op.copied'])),
                  );
                },
              ),
            ],
          ),
          opsFact(context, l['op.type'], l['op.typeOrder']),
          if (direct) ...[
            opsFact(context, l['pay.method'], p.method == null ? '—' : methodLabel(l, p.method!)),
            opsFact(context, l['pay.commission'], l['pay.commissionZero']),
            opsFact(
              context,
              l['pay.confirmation'],
              p.confirmedByRole == null
                  ? l['pay.notConfirmed']
                  : [
                      l['pay.confirmedBy.${p.confirmedByRole}'],
                      if (p.confirmedAt != null) formatWhen(s.lang, p.confirmedAt!.toLocal()),
                    ].join(', '),
            ),
          ] else ...[
            opsFact(
              context,
              s['finThCommission'],
              formatTenge(p.commissionTenge),
            ),
            opsFact(
              context,
              l['op.toPartner'],
              formatTenge(d.partnerPayableTenge),
            ),
            // Shown only when reversals made the net commission differ from the charged one.
            if (d.platformCommissionTenge != p.commissionTenge)
              opsFact(
                context,
                s['payPlatform'],
                formatTenge(d.platformCommissionTenge),
              ),
          ],
          if (p.discountTenge > 0)
            opsFact(
              context,
              p.promoCode == null ? l['op.discount'] : '${l['op.discount']} ${p.promoCode}',
              formatTenge(p.discountTenge),
            ),
          opsFact(context, s['payRefunded'], formatTenge(p.refundedTenge)),
          opsFact(context, l['op.refundable'], formatTenge(d.refundableTenge)),
          Text(
            direct ? '${l['pay.notice']} ${l['pay.receipt']}' : s['finLedgerNotice'],
            key: const Key('pay-notice'),
            style: t.bodySmall?.copyWith(color: muted),
          ),
        ],
      ),
    );
  }

  Widget _order(
    BuildContext context,
    Strings s,
    Loc l,
    FinancePaymentDetail d,
  ) => OpsCard(
    title: l['op.relatedOrder'],
    children: [
      Text(
        d.payment.orderNumber,
        style: Theme.of(context).textTheme.titleMedium
            ?.copyWith(color: Theme.of(context).colorScheme.primary),
      ),
      Text(d.payment.serviceTitle),
      const SizedBox(height: ZSpace.xs),
      opsFact(context, s['finThAmount'], formatTenge(d.payment.amountTenge)),
    ],
  );

  Widget _parties(
    BuildContext context,
    Strings s,
    Loc l,
    FinancePaymentDetail d,
  ) => OpsCard(
    title: l['op.participants'],
    children: [
      opsFact(context, l['op.partner'], d.payment.partnerName),
      Text(
        l['op.clientHidden'],
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: ZangarColors.of(context).muted),
      ),
    ],
  );

  Widget _history(
    BuildContext context,
    Strings s,
    Loc l,
    FinancePaymentDetail d,
  ) {
    String label(String type) {
      if (d.payment.mode == 'direct') return directEventLabel(l, type);
      final key = 'op.ev.${type.replaceFirst('payment.', '')}';
      final v = l[key];
      return v == key ? type : v;
    }

    return OpsCard(
      title: d.payment.mode == 'direct' ? l['pay.history'] : l['op.history'],
      children: [
        for (final e in d.timeline)
          Padding(
            padding: const EdgeInsets.only(bottom: ZSpace.xs),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.check_circle,
                  size: 16,
                  color: controlGreen,
                ),
                const SizedBox(width: ZSpace.xs),
                Expanded(
                  child: Text(
                    [
                      label(e.type),
                      if (e.actorRole != null) roleLabel(l, e.actorRole!),
                      if (e.amountTenge != null) formatTenge(e.amountTenge),
                      formatWhen(s.lang, e.createdAt.toLocal()),
                      if ((e.reason ?? '').isNotEmpty) e.reason!,
                    ].join(' · '),
                  ),
                ),
              ],
            ),
          ),
        if (d.payment.mode != 'direct' && d.settlement.isNotEmpty) ...[
          Text(s['payEntries'], style: Theme.of(context).textTheme.titleSmall),
          for (final leg in d.settlement)
            opsFact(
              context,
              _legLabel(s, leg.kind),
              formatTenge(leg.amountTenge),
            ),
        ],
      ],
    );
  }

  String _legLabel(Strings s, String kind) => switch (kind) {
    'partner_payable' => s['payKindPartner'],
    'platform_commission' => s['payKindCommission'],
    'commission_reversal' => '− ${s['payKindCommission']}',
    'partner_clawback' => s['payKindClawback'],
    _ => kind,
  };

  Widget _extra(
    BuildContext context,
    Strings s,
    Loc l,
    FinancePaymentDetail d,
  ) => OpsCard(
    title: l['op.extra'],
    children: [
      if (d.payment.mode == 'direct')
        opsFact(context, l['pay.filter.mode'], l['pay.mode.direct'])
      else
        opsFact(context, s['payProvider'], d.payment.provider),
      opsFact(context, l['op.currency'], d.payment.currency),
    ],
  );
}
