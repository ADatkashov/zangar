import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../shell/ref_card.dart';
import 'appointment.dart';
import 'beauty_api.dart';
import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'booking_actions.dart';
import 'booking_payment.dart';
import 'booking_row.dart';
import 'salon.dart';

/// One booking: summary, specialist, services, payment, review and the actions its status allows.
class BookingScreen extends StatefulWidget {
  const BookingScreen({super.key, required this.api, required this.id});
  final BeautyApi api;
  final String id;

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _Booking {
  const _Booking(this.visit, this.payment, this.review);
  final Appointment visit;
  final Payment? payment;
  final SalonReview? review;
}

class _BookingScreenState extends State<BookingScreen> {
  int _revision = 0;

  Future<_Booking> _load() async {
    final visit = await widget.api.appointment(widget.id);
    return _Booking(
      visit,
      visit.status == 'completed' ? await widget.api.payment(visit.id) : null,
      visit.reviewed ? await widget.api.appointmentReview(visit.id) : null,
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
        builder: (context, data, _) => _content(context, s, data),
      ),
    );
  }

  Widget _content(BuildContext context, BeautyStrings s, _Booking data) {
    final v = data.visit;
    final t = Theme.of(context).textTheme;
    final muted = ZangarColors.of(context).muted;
    return BeautyList(children: [
      RefCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('№ ${v.number}', style: t.titleSmall)),
            BeautyChip(s['s_${v.status}'], statusColors(context, v.status)),
          ]),
          const SizedBox(height: ZSpace.sm),
          Text(v.fullTitle, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          Text('${day(context, v.start)} · ${clock(v.start)}–${clock(v.end)} · ${v.minutes} ${s['min']}',
              style: t.bodyMedium?.copyWith(color: muted)),
          const SizedBox(height: ZSpace.sm),
          Row(children: [
            Expanded(child: Text(s['price'], style: t.bodyMedium?.copyWith(color: muted))),
            Text(visitPrice(s, v.priceFrom, v.price), style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          ]),
        ]),
      ),
      BeautyRows(children: [
        BeautyRow(
          initial: v.specialistName?.characters.first ?? '?',
          title: v.specialistName ?? s['noMaster'],
          subtitle: v.specialistId == null ? s['anyMaster'] : s['master'],
        ),
      ]),
      BeautyRows(children: [
        for (final item in v.items)
          BeautyRow(
            icon: Icons.content_cut,
            title: item.title,
            subtitle: '${item.minutes} ${s['min']}${item.buffer > 0 ? ' + ${item.buffer} ${s['min']} ${s['buffer']}' : ''}',
            trailing: Text(visitPrice(s, item.priceFrom, item.price), style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          ),
      ]),
      if (v.cancelReason != null) BeautyNote('${s['clientReason']}: ${v.cancelReason}'),
      if (data.payment != null) BookingPayment(api: widget.api, visit: v, payment: data.payment!, changed: _changed),
      if (data.review != null)
        BeautyRows(children: [
          BeautyRow(
            icon: Icons.star_outline,
            title: '${s['review']}: ${'★' * data.review!.rating}',
            subtitle: data.review!.comment,
          ),
        ]),
      if (v.status == 'pending') BeautyNote(s['confirmAssigns']),
      BookingActions(api: widget.api, visit: v, changed: _changed),
    ]);
  }
}
