import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// The two soft circles behind the empty-state art of the V3.1 reviews and income frames.
class _Halo extends StatelessWidget {
  const _Halo({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final soft = ZV31.of(context).primarySoft;
    return ExcludeSemantics(
      child: Container(
        width: 188,
        height: 188,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: soft.withValues(alpha: .5), shape: BoxShape.circle),
        child: Container(
          width: 128,
          height: 128,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: soft, shape: BoxShape.circle),
          child: child,
        ),
      ),
    );
  }
}

/// Three stars of the empty reviews frame, drawn from the shared icon set.
class ReviewStarsArt extends StatelessWidget {
  const ReviewStarsArt({super.key});

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return _Halo(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          ZV31Icon(ZV31Glyph.star, size: 30, color: z.accent),
          ZV31Icon(ZV31Glyph.star, size: 60, color: z.primary),
          ZV31Icon(ZV31Glyph.star, size: 30, color: z.accent),
        ],
      ),
    );
  }
}

/// The wallet of the empty income month.
class IncomeWalletArt extends StatelessWidget {
  const IncomeWalletArt({super.key});

  @override
  Widget build(BuildContext context) =>
      _Halo(child: Icon(Icons.account_balance_wallet_outlined, size: 56, color: ZV31.of(context).primary));
}
