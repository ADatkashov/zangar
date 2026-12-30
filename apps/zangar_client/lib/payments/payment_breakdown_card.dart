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
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    Widget row(String label, String value) => Row(children: [
          Expanded(child: Text(label, style: zHomeText(size: u(29), color: c.ink, height: 1.25))),
          Text(value, style: zHomeText(size: u(29), weight: FontWeight.w600, color: c.ink, height: 1.25)),
        ]);
    return Container(
      padding: EdgeInsets.all(u(30)),
      decoration: paymentCardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          row(s['payServiceCost'], formatPrice(amount + discount)),
          SizedBox(height: u(20)),
          if (discount > 0) ...[
            KeyedSubtree(key: const Key('pay-discount'), child: row(s['prDiscount'], '−${formatPrice(discount)}')),
            SizedBox(height: u(20)),
          ],
          Divider(height: 1, color: c.cardBorder),
          SizedBox(height: u(20)),
          Row(
            children: [
              Expanded(child: Text(s['payTotal'], style: zHomeText(size: u(31), weight: FontWeight.w800, color: c.ink, height: 1.25))),
              Text(formatPrice(amount), style: zHomeText(size: u(31), weight: FontWeight.w800, color: c.accent, height: 1.25)),
            ],
          ),
        ],
      ),
    );
  }
}
