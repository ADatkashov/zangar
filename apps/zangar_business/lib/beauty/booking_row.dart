import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../shell/ref_card.dart';
import 'appointment.dart';
import 'beauty_api.dart';
import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'booking_screen.dart';

String visitPrice(BeautyStrings s, bool from, int tenge) => from ? '${s['from']} ${money(tenge)}' : money(tenge);

/// Time, service, master, status and price of one booking; opens it and reloads the list afterwards.
class BookingRow extends StatelessWidget {
  const BookingRow({super.key, required this.api, required this.visit, required this.reload, this.showDate = false});
  final BeautyApi api;
  final Appointment visit;
  final Future<void> Function() reload;
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final t = Theme.of(context).textTheme;
    final muted = ZangarColors.of(context).muted;
    return RefCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        key: Key('booking-${visit.id}'),
        borderRadius: BorderRadius.circular(20),
        onTap: () async {
          await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookingScreen(api: api, id: visit.id)));
          await reload();
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
              width: 68,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(clock(visit.start), style: t.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                Text(showDate ? MaterialLocalizations.of(context).formatShortMonthDay(visit.start) : '${visit.minutes} ${s['min']}',
                    style: t.bodySmall?.copyWith(color: muted)),
              ]),
            ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(visit.fullTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                Text(visit.specialistName ?? s['noMaster'], style: t.bodySmall?.copyWith(color: muted)),
              ]),
            ),
            const SizedBox(width: ZSpace.sm),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              BeautyChip(s['s_${visit.status}'], statusColors(context, visit.status)),
              const SizedBox(height: 6),
              Text(visitPrice(s, visit.priceFrom, visit.price), style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            ]),
          ]),
        ),
      ),
    );
  }
}
