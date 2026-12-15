import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// Brand tile of a saved payment method. Generic glyphs on brand-tinted tiles — never the
/// providers' actual logos (trademark marks arrive only with a real PSP integration).
class PaymentBrandTile extends StatelessWidget {
  const PaymentBrandTile({super.key, required this.brand});

  final String brand;

  @override
  Widget build(BuildContext context) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final b = brand.toLowerCase();
    final (Color bg, IconData icon, Color fg) = b.contains('kaspi')
        ? (const Color(0xFFF0433A), Icons.smartphone_rounded, Colors.white)
        : b.contains('halyk')
            ? (const Color(0xFF15985C), Icons.account_balance_rounded, Colors.white)
            : b.contains('apple')
                ? (const Color(0xFF141414), Icons.phone_iphone_rounded, Colors.white)
                : b.contains('google')
                    ? (Colors.white, Icons.phone_android_rounded, const Color(0xFF5F6368))
                    : (c.accent, Icons.credit_card_rounded, Colors.white);
    return Container(
      width: u(84),
      height: u(84),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(u(24)),
        border: b.contains('google') ? Border.all(color: c.cardBorder, width: 1.2) : null,
      ),
      child: Icon(icon, size: u(46), color: fg),
    );
  }
}

/// Card surface of the payment screens (reference 09/21): white card, hairline border, 16 dp radius.
BoxDecoration paymentCardDecoration(BuildContext context) {
  final c = ZHomeColors.of(context);
  final u = context.hpx;
  return BoxDecoration(
    color: c.card,
    borderRadius: BorderRadius.circular(u(32)),
    border: Border.all(color: c.cardBorder, width: 1.2),
  );
}
