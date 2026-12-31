import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'booking_actions.dart';
import 'booking_payment.dart';
import 'booking_progress.dart';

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
      BizCard(
        padding: const EdgeInsets.all(ZSpace.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            BizChip(s['s_${v.status}'], statusColors(context, v.status)),
            Expanded(
              child: Text('${day(context, v.start)} · ${clock(v.start)}',
                  textAlign: TextAlign.end, style: t.bodySmall?.copyWith(color: muted)),
            ),
          ]),
          const SizedBox(height: ZSpace.sm),
          Text(v.fullTitle, style: t.titleLarge?.copyWith(fontSize: 23, fontWeight: FontWeight.w800)),
          Text('${v.number} · ${clock(v.start)}–${clock(v.end)} · ${v.minutes} ${s['min']}',
              style: t.bodyMedium?.copyWith(color: muted)),
          const Divider(height: ZSpace.lg),
          Row(children: [
            Expanded(child: Text(s['price'], style: t.bodyMedium?.copyWith(color: muted))),
            Text(visitPrice(s, v.priceFrom, v.price), style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          ]),
          if (v.discount > 0) ...[
            const SizedBox(height: ZSpace.sm),
            Row(children: [
              Expanded(child: Text('${s['discount']} · ${v.promoCode}', style: t.bodyMedium?.copyWith(color: muted))),
              Text('−${money(v.discount)}', key: const Key('booking-discount')),
            ]),
            const SizedBox(height: ZSpace.sm),
            Row(children: [
              Expanded(child: Text(s['toPay'], style: t.bodyMedium?.copyWith(color: muted))),
              Text(money(v.payable), key: const Key('booking-payable'), style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            ]),
          ],
          const Divider(height: ZSpace.lg),
          _Person(v),
        ]),
      ),
      BizRows(children: [
        for (final item in v.items)
          BizRow(
            icon: Icons.content_cut,
            title: item.title,
            subtitle: '${item.minutes} ${s['min']}${item.buffer > 0 ? ' + ${item.buffer} ${s['min']} ${s['buffer']}' : ''}',
            trailing: Text(visitPrice(s, item.priceFrom, item.price), style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          ),
      ]),
      if (v.cancelReason != null) BizNote('${s['clientReason']}: ${v.cancelReason}'),
      if (data.payment != null) BookingPayment(api: widget.api, visit: v, payment: data.payment!, changed: _changed),
      if (data.review != null)
        BizRows(children: [
          BizRow(
            icon: Icons.star_outline,
            title: '${s['review']}: ${'★' * data.review!.rating}',
            subtitle: data.review!.comment,
          ),
        ]),
      if (v.status == 'pending') BizNote(s['confirmAssigns']),
      BookingActions(api: widget.api, visit: v, changed: _changed),
      if (bookingSteps.contains(v.status)) ...[SectionTitle(s['progress']), BookingProgress(v.status)],
    ]);
  }
}

/// Who the visit is for, when the server says, and who does it.
class _Person extends StatelessWidget {
  const _Person(this.visit);
  final Appointment visit;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final client = visit.clientName;
    final master = visit.specialistName ?? s['noMaster'];
    final muted = t.bodySmall?.copyWith(color: z.muted);
    return Row(children: [
      CircleAvatar(
        backgroundColor: z.primaryContainer,
        foregroundColor: z.primary,
        child: Text((client ?? visit.specialistName ?? '?').characters.first),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(client ?? master, style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          Text(
              client != null
                  ? '${s['client']} · $master'
                  : (visit.specialistId == null ? s['anyMaster'] : s['master']),
              style: muted),
          if (visit.clientPhoneMasked != null) Text(visit.clientPhoneMasked!, style: muted),
          if (visit.clientContactSource == 'salon') Text(s['unverified'], key: const Key('client-unverified'), style: muted),
        ]),
      ),
    ]);
  }
}
