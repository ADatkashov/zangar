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
    final z = ZV31.of(context);
    final label = paymentMethodLabel(Strings.of(context), kind);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        key: ValueKey('pay-kind-$kind'),
        borderRadius: BorderRadius.circular(z.radiusCard),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                Icon(paymentKindIcon(kind), size: 24, color: z.ink),
                const SizedBox(width: 12),
                Expanded(child: Text(label, style: ZV31Text.bodyStrong.copyWith(color: z.ink))),
                const SizedBox(width: 8),
                Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, size: 22, color: selected ? z.primary : z.controlBorder),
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
    final z = ZV31.of(context);
    final own = instructions?.trim() ?? '';
    return PaymentCard(
      tinted: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PaymentText(s[paymentKinds.contains(kind) ? 'dpHow_$kind' : 'dpHow_other'], size: 28),
          if (own.isNotEmpty) ...[
            const SizedBox(height: 12),
            PaymentText(s['dpInstructionsTitle'], size: 26, weight: FontWeight.w700, hint: true),
            const SizedBox(height: 4),
            SelectableText(own, key: const Key('pay-instructions'), style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
          ],
        ],
      ),
    );
  }
}

