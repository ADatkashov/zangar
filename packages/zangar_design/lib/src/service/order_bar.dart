import 'package:material_ui/material_ui.dart';

import '../home/home_tokens.dart';
import 'details.dart' show zLargeText;

/// Pinned bottom bar with the purple gradient order button. [onPressed] null shows the disabled state.
class ZServiceOrderBar extends StatelessWidget {
  const ZServiceOrderBar({super.key, required this.label, required this.onPressed, this.busy = false, this.price, this.priceCaption});

  /// The formatted price shown left of the button (above it under large text); null shows only the button.
  final String? price;

  /// Short line over the price, e.g. «Фикс. цена».
  final String? priceCaption;
  final String label;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    final enabled = onPressed != null && !busy;
    return Container(
      decoration: BoxDecoration(
        color: c.page,
        border: Border(top: BorderSide(color: c.cardBorder, width: 1)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(u(26), u(28), u(26), u(22)),
          child: LayoutBuilder(builder: (context, box) {
            final button = Semantics(
            button: true,
            enabled: enabled,
            label: label,
            child: Material(
              color: Colors.transparent,
              child: Ink(
                decoration: BoxDecoration(
                  color: enabled ? ZHomeColors.primary : c.dotIdle,
                  borderRadius: BorderRadius.circular(u(28)),
                ),
                child: InkWell(
                  key: const Key('order-button'),
                  borderRadius: BorderRadius.circular(u(28)),
                  onTap: enabled ? onPressed : null,
                  child: Container(
                    constraints: BoxConstraints(minHeight: u(96)),
                    padding: EdgeInsets.symmetric(horizontal: u(24), vertical: u(14)),
                    alignment: Alignment.center,
                    child: busy
                        ? SizedBox(
                            width: u(44),
                            height: u(44),
                            child: const CircularProgressIndicator(strokeWidth: 3, color: Colors.white),
                          )
                        : Text(
                            label,
                            textAlign: TextAlign.center,
                            style: zHomeText(size: u(34), weight: FontWeight.w800, color: enabled ? Colors.white : c.hint, height: 1.2),
                          ),
                  ),
                ),
              ),
            ),
          );
            if (price == null) return button;
            final amount = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              if (priceCaption != null) Text(priceCaption!, style: zHomeText(size: u(24), color: c.hint, height: 1.2)),
              Text(price!, key: const Key('details-price'), style: zHomeText(size: u(40), weight: FontWeight.w800, color: c.price, height: 1.15)),
            ]);
            if (zLargeText(context)) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [amount, SizedBox(height: u(16)), button]);
            return Row(children: [Flexible(child: amount), SizedBox(width: u(28)), Expanded(child: button)]);
          }),
        ),
      ),
    );
  }
}
