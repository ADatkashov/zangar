import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_widgets.dart';
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatPrice;
import 'beauty_store.dart';
import 'beauty_text.dart';

/// Where the salon's proposed amount stands. Completing the visit never waits for it: without the client's consent
/// the booked (or last agreed) price applies.
class FinalPriceNotice extends StatelessWidget {
  const FinalPriceNotice({super.key, required this.visit});
  final Appointment visit;

  @override
  Widget build(BuildContext context) {
    final proposed = visit.finalPrice;
    final waiting = visit.finalPriceWaiting;
    final declined = visit.finalPriceStatus == 'declined' && !Appointment.closed.contains(visit.status);
    if (proposed == null || !(waiting || declined)) return const SizedBox.shrink();
    final s = Strings.of(context);
    final booked = formatPrice(visit.payable);
    return AccountTheme(builder: (context) {
      final z = ZV31.of(context);
      Widget row(String label, String value, {bool total = false}) => Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(children: [
              Expanded(child: Text(label, style: total ? ZV31Text.subtitle.copyWith(color: z.ink) : ZV31Text.body.copyWith(color: z.inkMuted))),
              const SizedBox(width: 12),
              Text(value, style: total ? ZV31Text.title.copyWith(color: z.ink) : ZV31Text.bodyStrong.copyWith(color: z.ink)),
            ]),
          );
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        child: Card(
          key: Key(waiting ? 'final-price-waiting' : 'final-price-declined'),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ZV31StatusTag(s[waiting ? 'beFpTag' : 'beFpDeclinedTag'], tone: ZV31Tone.warning),
              const SizedBox(height: 10),
              Semantics(header: true, child: Text(s[waiting ? 'beFpTitle' : 'beFpDeclinedTitle'], style: ZV31Text.title.copyWith(color: z.ink))),
              const SizedBox(height: 8),
              Text(s[waiting ? 'beFpBody' : 'beFpDeclinedBody'].replaceAll('{b}', booked), style: ZV31Text.body.copyWith(color: z.inkMuted)),
              row(s['beFpBooked'], priceText(s, visit.payable, from: showsFrom(visit))),
              row(s['beFpProposed'], formatPrice(proposed), total: true),
            ]),
          ),
        ),
      );
    });
  }
}

/// The client's consent to the proposed amount, or the refusal. Absent unless an answer is awaited.
class FinalPriceAnswer extends StatefulWidget {
  const FinalPriceAnswer({super.key, required this.store, required this.visit, required this.onChanged});
  final BeautyStore store;
  final Appointment visit;
  final Future<void> Function() onChanged;

  @override
  State<FinalPriceAnswer> createState() => _FinalPriceAnswerState();
}

class _FinalPriceAnswerState extends State<FinalPriceAnswer> {
  bool _busy = false;

  Future<void> _answer(int amount, {required bool accept}) async {
    final s = Strings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await widget.store.api.answerFinalPrice(widget.visit.id, amount, accept: accept);
    } on BeautyException catch (e) {
      // `price_changed` and the like: the visit is read again and shows what is proposed now.
      messenger.showSnackBar(SnackBar(content: Text(errorText(s, e))));
    }
    await widget.onChanged();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final amount = widget.visit.finalPrice;
    if (amount == null || !widget.visit.finalPriceWaiting) return const SizedBox.shrink();
    final s = Strings.of(context);
    return AccountTheme(
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          FilledButton(
            key: const Key('final-price-accept'),
            onPressed: _busy ? null : () => _answer(amount, accept: true),
            child: Text(s['beFpAccept'].replaceAll('{p}', formatPrice(amount)), textAlign: TextAlign.center),
          ),
          const SizedBox(height: 4),
          TextButton(
            key: const Key('final-price-decline'),
            onPressed: _busy ? null : () => _answer(amount, accept: false),
            child: Text(s['beFpDecline']),
          ),
        ]),
      ),
    );
  }
}
