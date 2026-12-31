import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_widgets.dart' show GradientPill;
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatPrice;
import 'payment_kinds.dart';
import 'payment_widgets.dart';
import 'payments_api.dart';

/// "I paid" was sent: nothing is paid until the business confirms.
class PaymentAwaitingCard extends StatelessWidget {
  const PaymentAwaitingCard({super.key, required this.payment, required this.onRefresh});
  final PaymentIntent payment;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return PaymentCard(
      key: const Key('pay-awaiting'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(child: CircleAvatar(radius: 28, backgroundColor: z.warningBg, child: Icon(Icons.schedule_rounded, size: 28, color: z.warningFg))),
        const SizedBox(height: 12),
        PaymentText(s['dpAwaitingTitle'], size: 34, weight: FontWeight.w800, center: true),
        const SizedBox(height: 8),
        PaymentText(s['dpAwaitingBody'], size: 28, hint: true, center: true),
        const SizedBox(height: 12),
        if (payment.method != null) PaymentRow(s['dpMethodRow'], paymentMethodLabel(s, payment.method!)),
        if (payment.claimedAt != null) PaymentRow(s['dpClaimedAt'], paymentWhen(s, payment.claimedAt!)),
        if (payment.method != null) ...[
          const SizedBox(height: 12),
          PaymentInstructionsCard(kind: payment.method!, instructions: payment.instructions),
        ],
        const SizedBox(height: 16),
        GradientPill(key: const Key('pay-refresh'), label: s['dpRefresh'], compact: true, onPressed: onRefresh),
      ]),
    );
  }
}

/// The business confirmed it received the money. Worded as its statement, never as a bank check.
class PaymentConfirmedCard extends StatelessWidget {
  const PaymentConfirmedCard({super.key, required this.payment, required this.onReturns, required this.onDone});
  final PaymentIntent payment;
  final VoidCallback onReturns;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final refunded = paymentRefundedLine(s, payment);
    return PaymentCard(
      key: const Key('pay-success'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(child: CircleAvatar(radius: 32, backgroundColor: z.successBg, child: Icon(Icons.check_rounded, size: 32, color: z.successFg))),
        const SizedBox(height: 12),
        PaymentText(s[payment.confirmedByRole == 'specialist' ? 'dpConfirmedSpecialist' : 'dpConfirmedBusiness'], size: 34, weight: FontWeight.w800, center: true),
        const SizedBox(height: 8),
        PaymentText(formatPrice(payment.amountTenge), size: 30, weight: FontWeight.w700, center: true),
        if (refunded != null) PaymentText(refunded, size: 27, hint: true, center: true),
        if (payment.confirmedAt != null) PaymentText(paymentWhen(s, payment.confirmedAt!), size: 27, hint: true, center: true),
        const SizedBox(height: 8),
        PaymentText(s['dpNotBank'], size: 26, hint: true, center: true),
        if (payment.openReturns > 0) ...[
          const SizedBox(height: 12),
          PaymentText(s['dpCheckReturn'], size: 29, weight: FontWeight.w700, center: true),
          PaymentLink(key: const Key('pay-returns'), label: s['dpDetails'], onTap: onReturns),
        ],
        const SizedBox(height: 16),
        GradientPill(key: const Key('pay-done'), label: s['payDone'], onPressed: onDone),
      ]),
    );
  }
}

class PaymentRejectedCard extends StatelessWidget {
  const PaymentRejectedCard({super.key, required this.reason});
  final String reason;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return PaymentCard(
      key: const Key('pay-rejected'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        PaymentText(s['dpRejectedTitle'], size: 31, weight: FontWeight.w800, color: ZV31.of(context).dangerFg),
        const SizedBox(height: 8),
        PaymentText(s['dpRejectedBody'].replaceFirst('{r}', reason), size: 28),
      ]),
    );
  }
}
