import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import 'payment_brand.dart';

/// Informational secure-payment row (reference 09): status decoration, not a control —
/// there is no client-side security toggle in the payment contract.
class SecurePaymentCard extends StatelessWidget {
  const SecurePaymentCard({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return Container(
      padding: EdgeInsets.all(u(30)),
      decoration: paymentCardDecoration(context),
      child: Row(
        children: [
          Container(
            width: u(96),
            height: u(96),
            decoration: BoxDecoration(color: c.tile, shape: BoxShape.circle),
            child: Icon(Icons.verified_user_outlined, size: u(52), color: c.accent),
          ),
          SizedBox(width: u(24)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s['paySecureTitle'], style: zHomeText(size: u(30), weight: FontWeight.w800, color: c.ink, height: 1.2)),
                SizedBox(height: u(4)),
                Text(s['paySecureSub'], style: zHomeText(size: u(26), color: c.hint, height: 1.3)),
              ],
            ),
          ),
          SizedBox(width: u(16)),
          Semantics(
            label: s['paySecureTitle'],
            toggled: true,
            child: Container(
              width: u(104),
              height: u(60),
              padding: EdgeInsets.all(u(6)),
              decoration: BoxDecoration(color: c.accent, borderRadius: BorderRadius.circular(u(60))),
              child: Align(
                alignment: Alignment.centerRight,
                child: Container(
                  width: u(48),
                  height: u(48),
                  decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                  child: Icon(Icons.lock_rounded, size: u(28), color: c.accent),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
