import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'booking_actions.dart';
import 'booking_payment.dart';
import 'booking_person.dart';
import 'booking_progress.dart';
import 'final_price.dart';

/// One booking: summary, specialist, services, payment, review and the actions its status allows.
class BookingScreen extends StatefulWidget {
  const BookingScreen({super.key, required this.api, required this.id});
  final BeautyApi api;
  final String id;

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _Booking {
  const _Booking(this.visit, this.payment, this.review, {required this.finalPrices});
  final Appointment visit;
  final Payment? payment;
  final SalonReview? review;

  /// False when the server does not send the final-amount fields: the step is then not offered.
  final bool finalPrices;
}

class _BookingScreenState extends State<BookingScreen> {
  int _revision = 0;

  Future<_Booking> _load() async {
    // Read as sent: the model cannot tell an empty final amount from a server without it.
    final sent = await widget.api.transport.object('GET', '/partner/appointments/${widget.id}');
    final visit = Appointment.fromJson(sent);
    return _Booking(
      visit,
      visit.status == 'completed' ? await widget.api.payment(visit.id) : null,
      visit.reviewed ? await widget.api.appointmentReview(visit.id) : null,
      finalPrices: sent.containsKey('finalPriceStatus'),
    );
  }

  /// Every change rebuilds the loader, so the screen shows what the server holds now (also after a refusal).
  void _changed() {
    if (mounted) setState(() => _revision++);
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    return BeautyPage(
      title: s['booking'],
      body: BeautyLoad<_Booking>(
        key: ValueKey(_revision),
        load: _load,
        builder: (context, data, _) => Column(children: [
          Expanded(child: _content(context, s, data)),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.only(bottom: 4),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: BookingActions(api: widget.api, visit: data.visit, changed: _changed),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _content(BuildContext context, BeautyStrings s, _Booking data) {
    final v = data.visit;
    final z = ZV31.of(context);
    final muted = ZV31Text.body.copyWith(color: z.inkMuted);
    final strong = ZV31Text.title.copyWith(color: z.ink);
    final when = DateUtils.isSameDay(v.start, CityTime.now()) ? s['today'] : day(context, v.start);
    Widget line(String label, Widget value) =>
        Row(children: [Expanded(child: Text(label, style: muted)), const SizedBox(width: 8), value]);
    return BeautyList(children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Align(alignment: Alignment.centerLeft, child: salonTag(context, v.status))),
        Text('№${v.number}', style: ZV31Text.caption.copyWith(color: z.inkMuted)),
      ]),
      Text(v.fullTitle, style: ZV31Text.section.copyWith(color: z.ink)),
      line(
          '$when ${clock(v.start)}–${clock(v.end)}',
          Text(visitPrice(s, v.priceFrom && v.agreedPrice == null, v.agreedPrice ?? v.price),
              key: const Key('booking-price'), style: strong)),
      if (v.discount > 0) ...[
        line('${s['discount']} · ${v.promoCode}',
            Text('−${money(v.discount)}', key: const Key('booking-discount'), style: muted)),
        line(s['toPay'], Text(money(v.payable), key: const Key('booking-payable'), style: strong)),
      ],
      BookingPerson(v),
      for (final item in v.items)
        line(
            '${item.title} · ${item.minutes} ${s['min']}${item.buffer > 0 ? ' + ${item.buffer} ${s['min']} ${s['buffer']}' : ''}',
            Text(visitPrice(s, item.priceFrom, item.price), style: ZV31Text.bodyStrong.copyWith(color: z.ink))),
      if (v.cancelReason != null) BizNote('${s['clientReason']}: ${v.cancelReason}'),
      if (data.finalPrices && hasFinalPrice(v)) FinalPriceCard(api: widget.api, visit: v, changed: _changed),
      if (data.payment != null) BookingPayment(api: widget.api, visit: v, payment: data.payment!, changed: _changed),
      if (data.review != null)
        ZV31ListRow(
          icon: ZV31Glyph.star,
          title: '${s['review']}: ${data.review!.rating} ${s['ofFive']}',
          subtitle: data.review!.comment,
          showChevron: false,
        ),
      if (v.status == 'pending') Text(s['confirmAssigns'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
      if (const {'confirmed', 'assigned', 'accepted', 'in_progress'}.contains(v.status)) BookingProgress(v.status),
    ]);
  }
}
