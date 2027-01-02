import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_widgets.dart' show GradientPill;
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatPrice;
import 'payment_widgets.dart';
import 'payments_api.dart';

/// A manual return; the client answers only once the business says the money was sent.
class PaymentReturnCard extends StatelessWidget {
  const PaymentReturnCard({super.key, required this.item, required this.busy, required this.onReceived, required this.onNotReceived});
  final PaymentReturn item;
  final bool busy;
  final VoidCallback onReceived;
  final VoidCallback onNotReceived;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    return PaymentCard(
      key: ValueKey('return-${item.id}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        PaymentText(s['dpReturnAmount'].replaceFirst('{amount}', formatPrice(item.amountTenge)), size: 31, weight: FontWeight.w800),
        PaymentText(s['dpRet_${item.state}'], size: 28, weight: FontWeight.w700),
        if (item.method != null) PaymentText(paymentMethodLabel(s, item.method!), size: 27, hint: true),
        if (item.reason.isNotEmpty) PaymentText(item.reason, size: 27, hint: true),
        if (item.closeNote != null) PaymentText(item.closeNote!, size: 27, hint: true),
        if (item.state == 'sent') ...[
          SizedBox(height: u(20)),
          GradientPill(key: ValueKey('return-confirm-${item.id}'), label: s['dpReturnReceived'], compact: true, onPressed: busy ? null : onReceived),
          PaymentLink(key: ValueKey('return-reject-${item.id}'), label: s['dpReturnNotReceived'], onTap: busy ? null : onNotReceived),
        ],
      ]),
    );
  }
}

Future<bool> askReturnReceived(BuildContext context, PaymentReturn item) async {
  final s = Strings.of(context);
  final yes = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      scrollable: true,
      title: Text(s['dpReturnReceived']),
      content: Text(s['dpReturnConfirmBody'].replaceFirst('{amount}', formatPrice(item.amountTenge))),
      actions: [
        TextButton(onPressed: () => Navigator.of(dialog).pop(false), child: Text(s['dpBack'])),
        FilledButton(key: const Key('return-confirm-yes'), onPressed: () => Navigator.of(dialog).pop(true), child: Text(s['dpReturnReceived'])),
      ],
    ),
  );
  return yes == true;
}

/// The mandatory reason of "the money did not arrive"; null when dismissed.
Future<String?> askReturnProblem(BuildContext context) => showDialog<String>(context: context, builder: (_) => const _ProblemDialog());

class _ProblemDialog extends StatefulWidget {
  const _ProblemDialog();

  @override
  State<_ProblemDialog> createState() => _ProblemDialogState();
}

class _ProblemDialogState extends State<_ProblemDialog> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return AlertDialog(
      scrollable: true,
      title: Text(s['dpReturnNotReceived']),
      content: TextField(
        key: const Key('return-reason'),
        controller: _text,
        maxLength: 500,
        minLines: 2,
        maxLines: 4,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(labelText: s['dpReturnReason']),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(s['dpBack'])),
        FilledButton(
          key: const Key('return-reason-send'),
          onPressed: _text.text.trim().isEmpty ? null : () => Navigator.of(context).pop(_text.text.trim()),
          child: Text(s['dpSend']),
        ),
      ],
    );
  }
}

/// Operation history, oldest first, exactly as the server recorded it.
class PaymentTimeline extends StatelessWidget {
  const PaymentTimeline({super.key, required this.entries, this.lastIsCurrent = false});
  final List<PaymentHistoryEntry> entries;

  /// The latest step is the one the payment stands at (a payment that is not paid yet).
  final bool lastIsCurrent;

  static const _types = {
    'payment.created', 'payment.method_changed', 'payment.claimed', 'payment.confirmed', 'payment.rejected', 'payment.cancelled',
    'payment.return_requested', 'payment.return_sent', 'payment.return_confirmed', 'payment.return_rejected', 'payment.return_cancelled',
  };
  static const _roles = {'consumer', 'business', 'specialist', 'control', 'system'};

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return Column(key: const Key('payment-timeline'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final e in entries)
        MergeSemantics(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ZV31TimelineItem(
              title: s[_types.contains(e.type) ? 'dpEv_${e.type.replaceAll('.', '_')}' : 'dpEv_other'],
              state: lastIsCurrent && e == entries.last ? ZV31StepState.current : ZV31StepState.done,
            ),
            // The shared item has no detail line: when, who, how much and why stand under its title.
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 36),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  [
                    paymentWhen(s, e.at),
                    if (_roles.contains(e.actorRole)) s['dpRole_${e.actorRole}'],
                    if (e.amountTenge != null) formatPrice(e.amountTenge!),
                  ].join(' · '),
                  style: ZV31Text.caption.copyWith(color: z.inkMuted),
                ),
                // The server's own marker of a mode switch is not a reason a person wrote.
                if (e.reason != null && e.reason!.isNotEmpty && e.reason != 'switched_to_direct') Text(e.reason!, style: ZV31Text.caption.copyWith(color: z.ink)),
              ]),
            ),
          ]),
        ),
    ]);
  }
}
