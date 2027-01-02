import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';

/// Informational secure-payment note: status text, not a control — the payment contract has no
/// client-side security switch.
class SecurePaymentCard extends StatelessWidget {
  const SecurePaymentCard({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return Row(children: [
      Icon(Icons.verified_user_outlined, size: 24, color: z.inkMuted),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s['paySecureTitle'], style: ZV31Text.label.copyWith(color: z.ink)),
          Text(s['paySecureSub'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
        ]),
      ),
    ]);
  }
}
