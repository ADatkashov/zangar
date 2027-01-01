import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// Brand tile of a saved payment method. Generic glyphs on brand-tinted tiles — never the
/// providers' actual logos (trademark marks arrive only with a real PSP integration).
class PaymentBrandTile extends StatelessWidget {
  const PaymentBrandTile({super.key, required this.brand});

  final String brand;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final b = brand.toLowerCase();
    final (Color bg, IconData icon, Color fg) = b.contains('kaspi')
        ? (const Color(0xFFF0433A), Icons.smartphone_rounded, Colors.white)
        : b.contains('halyk')
            ? (const Color(0xFF15985C), Icons.account_balance_rounded, Colors.white)
            : b.contains('apple')
                ? (const Color(0xFF141414), Icons.phone_iphone_rounded, Colors.white)
                : b.contains('google')
                    ? (Colors.white, Icons.phone_android_rounded, const Color(0xFF5F6368))
                    : (z.primary, Icons.credit_card_rounded, z.onPrimary);
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(z.radiusThumb),
        border: b.contains('google') ? Border.all(color: z.controlBorder) : null,
      ),
      child: Icon(icon, size: 20, color: fg),
    );
  }
}

/// Card surface of the payment screens (`V3/Card`).
BoxDecoration paymentCardDecoration(BuildContext context) {
  final z = ZV31.of(context);
  return BoxDecoration(color: z.surface, borderRadius: BorderRadius.circular(z.radiusCard));
}
