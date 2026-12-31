import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_calendar/zangar_calendar.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';

import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatPrice;
import 'beauty_text.dart';
import 'beauty_ui.dart';

/// Services, time, specialist, place and price of one visit.
class AppointmentFacts extends StatelessWidget {
  const AppointmentFacts({super.key, required this.item});
  final ClientAppointment item;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final a = item.visit;
    final upcoming = !Appointment.closed.contains(a.status);
    final strong = zHomeText(size: u(32), weight: FontWeight.w800, color: c.ink, height: 1.3);
    final plain = zHomeText(size: u(28), color: c.ink, height: 1.4);
    Widget block(String label, List<Widget> children) => Padding(
          padding: EdgeInsets.fromLTRB(u(37), 0, u(37), u(18)),
          child: BeautyCard(
            child: SizedBox(
              width: double.infinity,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: zHomeText(size: u(24), weight: FontWeight.w700, color: c.hint)),
                SizedBox(height: u(8)),
                ...children,
              ]),
            ),
          ),
        );
    return Column(children: [
      block(s['beServicesLabel'], [
        Text(a.fullTitle, style: strong),
        Text(minutesText(s, a.minutes), style: plain),
      ]),
      block(s['beWhenLabel'], [
        Text(visitTimeText(s, a.start), style: strong),
        if (upcoming) BookingCalendarButton(title: '${a.fullTitle} · ${item.partnerName}', start: a.start, end: a.end),
      ]),
      if (a.specialistName != null) block(s['beMasterLabel'], [Text(a.specialistName!, style: strong)]),
      block(s['beWhere'], [
        Text(item.partnerName, style: strong),
        if (item.address != null) Text(item.address!, style: plain),
        if (upcoming) MapActionButtons(latitude: item.latitude, longitude: item.longitude, address: item.address),
      ]),
      block(s['bePriceLabel'], [
        Text(priceText(s, a.payable, from: showsFrom(a)), key: const Key('appointment-price'), style: strong),
        if (a.discount > 0) Text(s['bePromoDiscount'].replaceAll('{d}', formatPrice(a.discount)).replaceAll('{c}', a.promoCode ?? ''), style: plain),
        if (showsFrom(a)) Text(s['beFromNote'], key: const Key('appointment-from-note'), style: plain),
        Text(s['bePayNote'], style: zHomeText(size: u(25), color: c.hint)),
      ]),
      if (a.cancelReason != null && a.cancelReason!.isNotEmpty) block(s['beCancelReason'], [Text(a.cancelReason!, style: plain)]),
    ]);
  }
}
