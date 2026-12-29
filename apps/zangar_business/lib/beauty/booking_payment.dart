import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../shell/ref_card.dart';
import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'text_prompt.dart';

/// Direct payment of a completed visit: the salon confirms what it received or rejects a client's claim.
class BookingPayment extends StatefulWidget {
  const BookingPayment({super.key, required this.api, required this.visit, required this.payment, required this.changed});
  final BeautyApi api;
  final Appointment visit;
  final Payment payment;
  final VoidCallback changed;

  @override
  State<BookingPayment> createState() => _BookingPaymentState();
}

class _BookingPaymentState extends State<BookingPayment> {
  late final _amount = TextEditingController(text: '${widget.payment.amount}');
  bool _busy = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _run(Future<Object?> Function() action) async {
    setState(() => _busy = true);
    await beautyRun(context, action);
    if (!mounted) return;
    setState(() => _busy = false);
    widget.changed();
  }

  Future<void> _reject() async {
    final s = BeautyStrings.of(context);
    final reason = await promptText(context, title: s['notReceived'], label: s['reason'], action: s['notReceived'], maxLength: 300);
    if (reason != null) await _run(() => widget.api.rejectPayment(widget.visit.id, reason));
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final p = widget.payment;
    final t = Theme.of(context).textTheme;
    Widget line(String label, String value) => Row(children: [Expanded(child: Text(label)), Text(value, style: t.titleSmall)]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      RefCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(s['payment'], style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
            BeautyChip(s['p_${p.status}'], statusColors(context, p.status)),
          ]),
          const SizedBox(height: ZSpace.sm),
          if (p.method != null) line(s['method'], s['m_${p.method}']),
          line(s['amount'], money(p.amount)),
          if (p.rejectionReason != null) line(s['reason'], p.rejectionReason!),
        ]),
      ),
      if (p.status == 'processing') ...[const SizedBox(height: 10), BeautyNote(s['claimNote'], warning: true, icon: Icons.warning_amber)],
      // Without a method the salon would have to state one; the client picks it first.
      if (p.status != 'succeeded' && p.method != null) ...[
        const SizedBox(height: 10),
        TextField(
          key: const Key('payment-amount'),
          controller: _amount,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: s['priceTenge']),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: ZSpace.sm),
        FilledButton(
          key: const Key('payment-confirm'),
          onPressed: _busy || int.tryParse(_amount.text) == null
              ? null
              : () => _run(() => widget.api.confirmPayment(widget.visit.id, int.parse(_amount.text))),
          child: Text(s['received']),
        ),
        if (p.status == 'processing') ...[
          const SizedBox(height: ZSpace.sm),
          OutlinedButton(key: const Key('payment-reject'), onPressed: _busy ? null : _reject, child: Text(s['notReceived'])),
        ],
      ],
    ]);
  }
}
