import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_calendar/zangar_calendar.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';

import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatPrice;
import 'beauty_text.dart';
import 'final_price.dart';

/// V3.1 facts of one visit: the label / value card with its total, then the way to the salon. Use under the V3.1 theme.
class AppointmentFacts extends StatelessWidget {
  const AppointmentFacts({super.key, required this.item});
  final ClientAppointment item;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final a = item.visit;
    final upcoming = !Appointment.closed.contains(a.status);
    // With a proposed amount the headline card is about the sum, so the time moves here.
    final proposal = FinalPriceNotice.shown(a);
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
    Widget card(List<Widget> children) => Card(
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
          ),
        );
    final price = priceText(s, a.payable, from: showsFrom(a));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      card([
        row(s['beWhere'], item.partnerName),
        row(s['beServicesLabel'], a.fullTitle),
        Align(alignment: Alignment.centerRight, child: Text(minutesText(s, a.minutes), style: caption)),
        if (a.specialistName != null) row(s['beMasterLabel'], a.specialistName!),
        if (proposal) row(s['beWhenLabel'], visitTimeText(s, a.start)),
        if (proposal) ...[
          row(s['beFpBooked'], price, valueKey: const Key('appointment-price')),
          row(s['beFpProposed'], formatPrice(a.finalPrice!), total: true),
        ] else
          row(s[a.agreedPrice != null ? 'beFpAgreed' : 'bePriceLabel'], price, total: true, valueKey: const Key('appointment-price')),
        if (a.discount > 0) Text(s['bePromoDiscount'].replaceAll('{d}', formatPrice(a.discount)).replaceAll('{c}', a.promoCode ?? ''), style: caption),
      ]),
      if (showsFrom(a))
        Padding(padding: const EdgeInsets.only(top: 8), child: Text(s['beFromNote'], key: const Key('appointment-from-note'), style: caption)),
      const SizedBox(height: 8),
      card([
        if (item.address != null) Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text(item.address!, style: ZV31Text.body.copyWith(color: z.ink))),
        if (upcoming) MapActionButtons(latitude: item.latitude, longitude: item.longitude, address: item.address),
        if (upcoming) BookingCalendarButton(title: '${a.fullTitle} · ${item.partnerName}', start: a.start, end: a.end),
      ]),
      if (a.cancelReason != null && a.cancelReason!.isNotEmpty) ...[
        const SizedBox(height: 8),
        card([row(s['beCancelReason'], a.cancelReason!)]),
      ],
    ]);
  }
}
