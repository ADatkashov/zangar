import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import 'payment_widgets.dart';
import 'payments_api.dart';

IconData paymentKindIcon(String kind) => switch (kind) {
      'kaspi_qr' => Icons.qr_code_2_rounded,
      'remote' => Icons.send_to_mobile_rounded,
      'cash' => Icons.payments_outlined,
      'card_pos' => Icons.credit_card_rounded,
      _ => Icons.storefront_outlined,
    };

/// One selectable way of paying (reference 09 radio row, with a generic glyph, no provider logos).
class PaymentKindRow extends StatelessWidget {
  const PaymentKindRow({super.key, required this.kind, required this.selected, required this.onTap});
  final String kind;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final label = paymentMethodLabel(Strings.of(context), kind);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        key: ValueKey('pay-kind-$kind'),
        borderRadius: BorderRadius.circular(u(32)),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: u(28), vertical: u(22)),
            child: Row(
              children: [
                Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, size: u(52), color: selected ? c.accent : c.dotIdle),
                SizedBox(width: u(20)),
                Container(
                  width: u(84),
                  height: u(84),
                  decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(u(24))),
                  child: Icon(paymentKindIcon(kind), size: u(46), color: c.accent),
                ),
                SizedBox(width: u(22)),
                Expanded(child: PaymentText(label, size: 30, weight: FontWeight.w700)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// How to pay with the selected option. The partner's text is plain selectable text: never a link.
class PaymentInstructionsCard extends StatelessWidget {
  const PaymentInstructionsCard({super.key, required this.kind, this.instructions});
  final String kind;
  final String? instructions;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final own = instructions?.trim() ?? '';
    return PaymentCard(
      tinted: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PaymentText(s[paymentKinds.contains(kind) ? 'dpHow_$kind' : 'dpHow_other'], size: 28),
          if (own.isNotEmpty) ...[
            SizedBox(height: u(20)),
            PaymentText(s['dpInstructionsTitle'], size: 26, weight: FontWeight.w700, hint: true),
            SizedBox(height: u(6)),
            SelectableText(own, key: const Key('pay-instructions'), style: zHomeText(size: u(29), weight: FontWeight.w600, color: c.ink, height: 1.35)),
          ],
        ],
      ),
    );
  }
}

