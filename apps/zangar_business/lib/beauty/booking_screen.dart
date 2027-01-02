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

/// One booking (V3-150..153): summary, people, progress or payment, and the actions its status allows.
class BookingScreen extends StatefulWidget {
  const BookingScreen({super.key, required this.api, required this.id});
  final BeautyApi api;
  final String id;

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _Booking {
  const _Booking(this.visit, this.payment, this.commission, this.review, {required this.finalPrices});
  final Appointment visit;
  final Payment? payment;
  final int? commission;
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
    // Also as sent: the model has no commission.
    final paid = visit.status == 'completed'
        ? await widget.api.transport.object('GET', '/partner/appointments/${visit.id}/payment')
        : null;
    return _Booking(
      visit,
      paid == null ? null : Payment.fromJson(paid),
      paid?['commissionTenge'] as int?,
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
            minimum: const EdgeInsets.only(bottom: 24),
            child: BookingActions(
                api: widget.api,
                visit: data.visit,
                payment: data.payment,
                finalPrices: data.finalPrices,
                changed: _changed),
          ),
        ]),
      ),
    );
  }

  Widget _content(BuildContext context, BeautyStrings s, _Booking data) {
    final v = data.visit;
    final z = ZV31.of(context);
    final muted = ZV31Text.body.copyWith(color: z.inkMuted);
    final strong = ZV31Text.section.copyWith(color: z.ink);
    final times = '${clock(v.start)}–${clock(v.end)}';
    // A visit under way or over needs no "today".
    final String when;
    if (!DateUtils.isSameDay(v.start, CityTime.now())) {
      when = '${day(context, v.start)} $times';
    } else {
      when = const {'in_progress', 'completed'}.contains(v.status) ? times : '${s['today']} $times';
    }
    final from = v.priceFrom && v.agreedPrice == null && v.status != 'completed';
    Widget line(String label, Widget value) =>
        Row(children: [Expanded(child: Text(label, style: muted)), const SizedBox(width: 8), value]);
    final blocks = <Widget>[
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Align(alignment: Alignment.centerLeft, child: salonTag(context, v.status))),
          Text('№${v.number}', style: ZV31Text.caption.copyWith(color: z.inkMuted)),
        ]),
        Text(v.fullTitle, style: ZV31Text.title.copyWith(color: z.ink)),
        line(when,
            Text(visitPrice(s, from, v.agreedPrice ?? v.price), key: const Key('booking-price'), style: strong)),
        if (v.discount > 0) ...[
          line('${s['discount']} · ${v.promoCode}',
              Text('−${money(v.discount)}', key: const Key('booking-discount'), style: muted)),
          line(s['toPay'], Text(money(v.payable), key: const Key('booking-payable'), style: strong)),
        ],
      ]),
      BookingPerson(v,
          onMaster: v.status == 'assigned' || v.status == 'accepted'
              ? () => changeMaster(context, widget.api, v, _changed)
              : null),
      if (v.status == 'pending')
        for (final item in v.items)
          ZV31SummaryLine(
              label: '${item.title} · ${item.minutes} ${s['min']}', value: visitPrice(s, item.priceFrom, item.price)),
      if (v.cancelReason != null) BizNote('${s['clientReason']}: ${v.cancelReason}'),
      if (data.finalPrices && hasFinalPrice(v)) FinalPriceStatus(v),
      if (data.payment != null) BookingPayment(payment: data.payment!, commission: data.commission),
      if (data.review != null)
        ZV31ListRow(
          icon: ZV31Glyph.starOutline,
          title: '${s['review']}: ${data.review!.rating} ${s['ofFive']}',
          subtitle: data.review!.comment,
          showChevron: false,
        ),
      if (v.status == 'pending') Text(s['confirmAssigns'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
      if (const {'confirmed', 'assigned', 'accepted', 'in_progress'}.contains(v.status)) BookingProgress(v.status),
    ];
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      itemCount: blocks.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, i) => blocks[i],
    );
  }
}
