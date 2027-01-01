import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import 'payment_widgets.dart';
import 'payments_api.dart';

/// One selectable way of paying (V3.1 127:103902): its own card with the name, what the client does and a radio.
class PaymentKindRow extends StatelessWidget {
  const PaymentKindRow({super.key, required this.kind, required this.selected, required this.onTap});
  final String kind;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final label = paymentMethodLabel(s, kind);
    final sub = s[paymentKinds.contains(kind) ? 'dpSub_$kind' : 'dpSub_other'];
    return Semantics(
      button: true,
      selected: selected,
      label: '$label, $sub',
      excludeSemantics: true,
      onTap: onTap,
      child: Card(
        margin: const EdgeInsets.only(bottom: 10),
        child: InkWell(
          key: ValueKey('pay-kind-$kind'),
          borderRadius: BorderRadius.circular(z.radiusCard),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
              child: Row(spacing: 12, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
                    Text(label, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
                    Text(sub, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                  ]),
                ),
                Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, size: 24, color: selected ? z.primary : z.controlBorder),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// The partner's own instruction, plain selectable text: never a link.
class PaymentInstructionsCard extends StatelessWidget {
  const PaymentInstructionsCard({super.key, required this.instructions});
  final String instructions;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return PaymentCard(
      tinted: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 4,
        children: [
          PaymentText(s['dpInstructionsTitle'], size: 26, weight: FontWeight.w700, hint: true),
          SelectableText(instructions, key: const Key('pay-instructions'), style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
        ],
      ),
    );
  }
}

/// The partner's instruction while paying (V3.1 171:367649).
Future<void> showPartnerInstructions(BuildContext context, String instructions) {
  final s = Strings.of(context);
  return showDialog<void>(
    context: context,
    builder: (dialog) {
      final z = ZV31.of(dialog);
      return AlertDialog(
        scrollable: true,
        title: Text(s['dpInstructionsTitle']),
        content: SelectableText(instructions, key: const Key('pay-instructions'), style: ZV31Text.body.copyWith(color: z.inkMuted)),
        actionsAlignment: MainAxisAlignment.center,
        actions: [TextButton(onPressed: () => Navigator.of(dialog).pop(), child: Text(s['dpBack']))],
      );
    },
  );
}
