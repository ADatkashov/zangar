import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatPrice;
import 'beauty_text.dart';
import 'final_price.dart';

/// V3.1 facts of one visit: the label / value card with its total. Use under the V3.1 theme.
class AppointmentFacts extends StatelessWidget {
  const AppointmentFacts({super.key, required this.item});
  final ClientAppointment item;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final a = item.visit;
    // With a proposed amount the card compares it with the price in force.
    final proposal = FinalPriceNotice.shown(a);
    final declined = proposal && !a.finalPriceWaiting;
    final muted = ZV31Text.body.copyWith(color: z.inkMuted);
    final caption = ZV31Text.caption.copyWith(color: z.inkMuted);
    // A Wrap, so a long value drops under its label instead of overflowing at large text.
    Widget row(String label, String value, {bool total = false, Key? valueKey}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: SizedBox(
            width: double.infinity,
            child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, children: [
              Text(label, style: total ? ZV31Text.subtitle.copyWith(color: z.ink) : muted),
              Text(value, key: valueKey, textAlign: TextAlign.end, style: total ? ZV31Text.title.copyWith(color: z.ink) : ZV31Text.bodyStrong.copyWith(color: z.ink)),
            ]),
          ),
        );
    final price = priceText(s, a.payable, from: showsFrom(a));
    final booked = a.agreedPrice != null ? 'beFpAgreed' : 'beFpBooked';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Card(
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            row(s['beWhere'], item.partnerName),
            row(s['beServicesLabel'], a.fullTitle),
            if (declined) ...[
              row(s['beFpProposed'], formatPrice(a.finalPrice!)),
              row(s['beFpCurrent'], price, total: true, valueKey: const Key('appointment-price')),
            ] else if (proposal) ...[
              row(s[booked], price, valueKey: const Key('appointment-price')),
              row(s['beFpFinal'], formatPrice(a.finalPrice!), total: true),
            ] else
              row(s[a.agreedPrice != null ? 'beFpAgreed' : 'beCost'], price, total: true, valueKey: const Key('appointment-price')),
            if (a.discount > 0) Text(s['bePromoDiscount'].replaceAll('{d}', formatPrice(a.discount)).replaceAll('{c}', a.promoCode ?? ''), style: caption),
          ]),
        ),
      ),
      // The "from" price must say what it means; the proposal card already does.
      if (showsFrom(a) && !proposal)
        Padding(padding: const EdgeInsets.only(top: 8), child: Text(s['beFromNote'], key: const Key('appointment-from-note'), style: caption)),
    ]);
  }
}
