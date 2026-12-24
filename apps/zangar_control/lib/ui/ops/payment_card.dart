import 'package:flutter/services.dart';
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
  final _pending = RefundAttempt();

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
    ).showSnackBar(SnackBar(content: Text(Loc.of(context)['op.refundDone'])));
  }

  @override
  Widget build(BuildContext context) {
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
                        if (d.refundableTenge > 0 &&
                            AccessScope.can(context, Perm.financeWrite)) ...[
                          const SizedBox(height: ZSpace.md),
                          OutlinedButton.icon(
                            key: const Key('pay-refund'),
                            onPressed: () => _refund(d),
                            icon: const Icon(Icons.replay),
                            label: Text(l['op.refund']),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ],
            ),
    );
  }

  Widget _summary(
    BuildContext context,
    Strings s,
    Loc l,
    FinancePaymentDetail d,
  ) {
    final p = d.payment;
    final t = Theme.of(context).textTheme;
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
                label: paymentStatusLabel(s, p.status),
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
          opsFact(context, s['payRefunded'], formatTenge(p.refundedTenge)),
          opsFact(context, l['op.refundable'], formatTenge(d.refundableTenge)),
          Text(
            s['finLedgerNotice'],
            style: t.bodySmall?.copyWith(color: ZangarColors.of(context).muted),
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
      final key = 'op.ev.${type.replaceFirst('payment.', '')}';
      final v = l[key];
      return v == key ? type : v;
    }

    return OpsCard(
      title: l['op.history'],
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
                  color: Color(0xFF2FA46E),
                ),
                const SizedBox(width: ZSpace.xs),
                Expanded(
                  child: Text(
                    [
                      label(e.type),
                      if (e.amountTenge != null) formatTenge(e.amountTenge),
                      formatWhen(s.lang, e.createdAt.toLocal()),
                      if ((e.reason ?? '').isNotEmpty) e.reason!,
                    ].join(' · '),
                  ),
                ),
              ],
            ),
          ),
        if (d.settlement.isNotEmpty) ...[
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
      opsFact(context, s['payProvider'], d.payment.provider),
      opsFact(context, l['op.currency'], d.payment.currency),
    ],
  );
}
