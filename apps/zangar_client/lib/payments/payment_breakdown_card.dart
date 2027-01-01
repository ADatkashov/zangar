import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatPrice;
import 'payment_widgets.dart';

/// Price, promo discount and total of an online payment, all as the server reports them.
class PaymentBreakdownCard extends StatelessWidget {
  const PaymentBreakdownCard({super.key, required this.amount, required this.discount});

  /// What is to be paid, after [discount].
  final int amount;
  final int discount;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return PaymentCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        PaymentRow(s['payServiceCost'], formatPrice(amount + discount)),
        if (discount > 0) ...[const SizedBox(height: 8), PaymentRow(s['prDiscount'], '−${formatPrice(discount)}', key: const Key('pay-discount'))],
        Divider(height: 24, color: z.divider),
        PaymentRow(s['payTotal'], formatPrice(amount), strong: true),
      ]),
    );
  }
}
