import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../admin/access.dart';
import '../admin/access_scope.dart';
import '../finance/finance_api.dart';
import 'amount_format.dart';
import 'finance_display.dart';
import 'localization/loc.dart';
import 'localization/orders_v31_loc.dart';
import 'ops/payment_card.dart';
import 'ops/refund_dialog.dart';
import 'order_v31.dart';
import 'strings.dart';

/// Order payment tab for a direct payment (ADR 019, Figma 127:248702): the payment with who confirmed it, its movements
/// and the commission. Nothing passed through ZANGAR.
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

  /// The payment card of the finance section, with the history and the returns of this payment.
  Future<void> _openCard(BuildContext context) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PaymentCardScreen(api: finance, intentId: detail.payment.intentId),
      ),
    );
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
        AccessScope.can(context, Perm.financeWrite) && detail.refundableTenge > 0 && (p.status == 'succeeded' || p.status == 'partially_refunded');
    final summary = OrderCard31(
      title: s['odTabPayment'],
      children: [
        OrderLine31(s['payStatus'], directAwareStatus(l, p.status, mode: p.mode, confirmedByRole: p.confirmedByRole)),
        OrderLine31(s['payAmount'], formatTenge(p.amountTenge), shortValue: true),
        OrderLine31(s['payRefunded'], formatTenge(p.refundedTenge), shortValue: true),
        OrderLine31(l['pay.order.mode'], l['pay.order.direct']),
        Text(l['pay.order.cancelNote'], style: muted),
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
    // A movement opens the payment card; the frame draws no separate link to it.
    Widget movement(String key, String title, DateTime at, int amountTenge) => InkWell(
      key: Key(key),
      onTap: () => _openCard(context),
      child: OrderTileRow31(glyph: ZV31Glyph.wallet, title: title, subtitle: formatWhen(s.lang, at.toLocal()), trailing: formatTenge(amountTenge)),
    );
    final movements = OrderCard31(
      key: const Key('pay-movements'),
      title: orderV31Text(context, 'moves'),
      children: [
        movement('pay-open-card', l['pay.order.clientPayment'], p.createdAt, p.amountTenge),
        for (final r in detail.returns)
          if (r.state != 'cancelled')
            movement(
              'pay-move-${r.id}',
              l[r.state == 'confirmed' ? 'pay.order.refunded' : 'pay.order.returnRequested'],
              r.closedAt ?? r.createdAt,
              r.amountTenge,
            ),
      ],
    );
    final commission = OrderCard31(
      key: const Key('pay-commission'),
      title: orderV31Text(context, 'commission'),
      children: [
        OrderLine31(s['payCommission'], '${formatTenge(p.commissionTenge)} · ${_percent(p.commissionTenge, p.amountTenge)} %', shortValue: true),
        OrderLine31(
          l['pay.order.accrued'],
          detail.partnerPayableTenge == 0 ? l['pay.order.noAccrual'] : formatTenge(detail.partnerPayableTenge),
          shortValue: true,
        ),
        OrderLine31(s['payPlatform'], formatTenge(detail.platformCommissionTenge), shortValue: true),
        Text(l['pay.order.note'], style: muted),
      ],
    );
    return OrderColumns31(key: const Key('pay-direct'), startWidth: 420, start: [summary], end: [movements, commission]);
  }

  static int _percent(int part, int whole) => whole == 0 ? 0 : (part * 100 / whole).round();
}
