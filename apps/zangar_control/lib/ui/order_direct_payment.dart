import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../admin/access.dart';
import '../admin/access_scope.dart';
import '../finance/finance_api.dart';
import 'amount_format.dart';
import 'finance_display.dart';
import 'localization/loc.dart';
import 'ops/payment_card.dart';
import 'ops/refund_dialog.dart';
import 'order_v31.dart';
import 'strings.dart';

/// Order payment tab for a direct payment (ADR 019, Figma 127:248702): method, who confirmed receipt and the history.
/// No settlement or partner accrual: nothing passed through ZANGAR.
class OrderDirectPaymentCards extends StatelessWidget {
  const OrderDirectPaymentCards({super.key, required this.detail, required this.finance, this.onChanged, this.attempt});
  final FinancePaymentDetail detail;
  final FinanceApi finance;

  /// The payment card was opened or a refund was asked, so something may have changed.
  final VoidCallback? onChanged;
  final RefundAttempt? attempt;

  Future<void> _refund(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final done = Loc.of(context)['pay.refundDone'];
    final result = await showDialog<FinancePaymentDetail>(
      context: context,
      barrierDismissible: false,
      builder: (_) => OrderV31Theme(
        builder: (_) => RefundDialog(
          api: finance,
          intentId: detail.payment.intentId,
          refundable: detail.refundableTenge,
          attempt: attempt ?? RefundAttempt.forIntent(detail.payment.intentId),
          direct: true,
        ),
      ),
    );
    if (result != null) messenger.showSnackBar(SnackBar(content: Text(done)));
    // An unanswered or rejected attempt is also a reason to read what the server holds now.
    onChanged?.call();
  }

  @override
  Widget build(BuildContext context) => OrderV31Theme(builder: _cards);

  Widget _cards(BuildContext context) {
    final s = Strings.of(context);
    final l = Loc.of(context);
    final p = detail.payment;
    final z = ZV31.of(context);
    final muted = ZV31Text.micro.copyWith(color: z.inkMuted);
    // The same condition as on the payment card of the finance section.
    final canRefund =
        AccessScope.can(context, Perm.financeWrite) &&
        detail.refundableTenge > 0 &&
        (p.status == 'succeeded' || p.status == 'partially_refunded');
    final tone = switch (p.status) {
      'succeeded' => ZV31Tone.success,
      'failed' || 'cancelled' => ZV31Tone.danger,
      'refunded' || 'partially_refunded' => ZV31Tone.warning,
      _ => ZV31Tone.info,
    };
    final summary = OrderCard31(
      title: l['pay.mode.direct'],
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: ZV31StatusTag(
            directAwareStatus(l, p.status, mode: p.mode, confirmedByRole: p.confirmedByRole),
            tone: tone,
          ),
        ),
        const SizedBox(height: 4),
        OrderLine31(s['payAmount'], formatTenge(p.amountTenge)),
        OrderLine31(s['payRefunded'], formatTenge(p.refundedTenge)),
        OrderLine31(l['pay.method'], p.method == null ? '—' : methodLabel(l, p.method!)),
        OrderLine31(l['pay.commission'], l['pay.commissionZero']),
        OrderLine31(
          l['pay.confirmation'],
          p.confirmedByRole == null
              ? l['pay.notConfirmed']
              : [
                  l['pay.confirmedBy.${p.confirmedByRole}'],
                  if (p.confirmedAt != null) formatWhen(s.lang, p.confirmedAt!.toLocal()),
                ].join(', '),
        ),
        if (p.openReturns > 0) OrderLine31(l['pay.openReturns'], '${p.openReturns}'),
        Text('${l['pay.notice']} ${l['pay.receipt']}', style: muted),
        const SizedBox(height: 4),
        Text(s['oaCancelNote'], style: muted),
        if (canRefund) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const Key('order-pay-refund'),
            onPressed: () => _refund(context),
            icon: const Icon(Icons.refresh, size: 20),
            label: Text(l['pay.refund'], textAlign: TextAlign.center),
          ),
        ],
      ],
    );
    final history = OrderCard31(
      title: l['pay.history'],
      children: [
        for (final e in detail.timeline)
          OrderTileRow31(
            glyph: ZV31Glyph.clock,
            title: directEventLabel(l, e.type),
            subtitle: [
              if (e.actorRole != null) roleLabel(l, e.actorRole!),
              formatWhen(s.lang, e.createdAt.toLocal()),
              if ((e.reason ?? '').isNotEmpty) e.reason!,
            ].join(' · '),
            trailing: e.amountTenge == null ? null : formatTenge(e.amountTenge),
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            key: const Key('pay-open-card'),
            onPressed: () async {
              await Navigator.of(context).push<void>(
                MaterialPageRoute<void>(builder: (_) => PaymentCardScreen(api: finance, intentId: p.intentId)),
              );
              onChanged?.call();
            },
            child: Text(s['finDetails']),
          ),
        ),
      ],
    );
    return OrderColumns31(key: const Key('pay-direct'), start: [summary], end: [history]);
  }
}
