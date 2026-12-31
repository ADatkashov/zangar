import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'booking_person.dart';

/// The server's limit of a final amount.
const _maxAmount = 100000000;

/// What is in force for a "from" price before any discount: the last agreed amount, else the booked price.
int _inForce(Appointment v) => v.agreedPrice ?? v.price;

/// The server takes an amount only for a standing, not yet completed visit whose money is not on the way.
bool _open(Appointment v) =>
    const {'confirmed', 'assigned', 'accepted', 'in_progress'}.contains(v.status) &&
    !const {'processing', 'succeeded'}.contains(v.paymentStatus);

/// Whether the booking has anything to say about a final amount. A fixed price never does.
bool hasFinalPrice(Appointment v) =>
    v.priceFrom &&
    !const {'pending', 'cancelled', 'declined', 'no_show'}.contains(v.status) &&
    (_open(v) || v.finalPrice != null || v.agreedPrice != null);

/// The final amount of a "from" price: what was sent, the client's answer and what is in force. Completing the visit
/// does not depend on any of it.
class FinalPriceCard extends StatelessWidget {
  const FinalPriceCard({super.key, required this.api, required this.visit, required this.changed});
  final BeautyApi api;
  final Appointment visit;
  final VoidCallback changed;

  /// `accepted`, `declined`, `waiting`, `lapsed` (unanswered at completion) or `none`.
  String get _state => switch (visit.finalPriceStatus) {
        'proposed' => visit.finalPriceWaiting ? 'waiting' : 'lapsed',
        final answer? => answer,
        null => 'none',
      };

  Future<void> _edit(BuildContext context) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => FinalPriceScreen(api: api, visit: visit)));
    changed();
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final state = _state;
    final colors = switch (state) {
      'accepted' => z.success,
      'waiting' => z.pending,
      'declined' => statusColors(context, 'disputed'),
      _ => z.neutral,
    };
    final note = switch (state) {
      'declined' when !_open(visit) => s['fpNoteClosed'],
      _ => s['fpNote_$state'],
    };
    Widget line(String label, int amount, String key) => Padding(
          padding: const EdgeInsets.only(top: ZSpace.sm),
          child: Row(children: [
            Expanded(child: Text(label, style: t.bodyMedium?.copyWith(color: z.muted))),
            Text(money(amount), key: Key(key), style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          ]),
        );
    return Column(key: const Key('final-price'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      BizCard(
        padding: const EdgeInsets.all(ZSpace.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s['finalPrice'], style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          if (state != 'none') ...[const SizedBox(height: ZSpace.sm), BizChip(s['fp_$state'], colors)],
          if (visit.finalPrice != null && state != 'accepted') line(s['fpSent'], visit.finalPrice!, 'final-price-sent'),
          if (visit.agreedPrice != null) line(s['fpAgreed'], visit.agreedPrice!, 'final-price-agreed'),
        ]),
      ),
      const SizedBox(height: 10),
      BizNote(note.replaceAll('{amount}', money(_inForce(visit))), warning: state == 'declined'),
      if (_open(visit)) ...[
        const SizedBox(height: 10),
        OutlinedButton(
          key: const Key('final-price-edit'),
          onPressed: () => _edit(context),
          child: Text(s[visit.finalPrice == null ? 'fpSet' : 'fpChange']),
        ),
      ],
    ]);
  }
}

/// The salon names the final amount and sends it to the client.
class FinalPriceScreen extends StatefulWidget {
  const FinalPriceScreen({super.key, required this.api, required this.visit});
  final BeautyApi api;
  final Appointment visit;

  @override
  State<FinalPriceScreen> createState() => _FinalPriceScreenState();
}

class _FinalPriceScreenState extends State<FinalPriceScreen> {
  late final _amount = TextEditingController(text: widget.visit.finalPrice?.toString() ?? '');
  bool _busy = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  int? get _value {
    final amount = int.tryParse(_amount.text);
    return amount != null && amount >= widget.visit.price && amount <= _maxAmount ? amount : null;
  }

  Future<void> _send(int amount) async {
    setState(() => _busy = true);
    final sent = await beautyRun(context, () => widget.api.proposeFinalPrice(widget.visit.id, amount));
    if (!mounted) return;
    setState(() => _busy = false);
    if (sent) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final t = Theme.of(context).textTheme;
    final muted = t.bodyMedium?.copyWith(color: ZangarColors.of(context).muted);
    final v = widget.visit;
    final value = _value;
    return BeautyPage(
      title: s['finalPrice'],
      bottom: FilledButton(
        key: const Key('final-price-send'),
        onPressed: _busy || value == null ? null : () => _send(value),
        child: Text(s['fpSend']),
      ),
      body: BeautyList(children: [
        Row(children: [
          BizChip(s['s_${v.status}'], statusColors(context, v.status)),
          Expanded(child: Text(v.number, textAlign: TextAlign.end, style: muted)),
        ]),
        Text(v.fullTitle, style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
        Row(children: [
          Expanded(child: Text('${clock(v.start)}–${clock(v.end)}', style: muted)),
          Text(visitPrice(s, true, v.price), style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        ]),
        BookingPerson(v),
        const Divider(),
        Text(s['fpField'], style: muted?.copyWith(fontWeight: FontWeight.w700)),
        TextField(
          key: const Key('final-price-amount'),
          controller: _amount,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onChanged: (_) => setState(() {}),
        ),
        Text(s['fpMinimum'].replaceAll('{amount}', money(v.price)), style: t.titleSmall),
        BizNote(s['fpConsent'].replaceAll('{amount}', money(_inForce(v)))),
      ]),
    );
  }
}
