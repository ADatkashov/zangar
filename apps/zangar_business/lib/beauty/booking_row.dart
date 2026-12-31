import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'booking_screen.dart';

/// The V2 booking card; opens the booking and reloads the list afterwards. The client line appears only when the server
/// sends the client's name.
class BookingRow extends StatelessWidget {
  const BookingRow({super.key, required this.api, required this.visit, required this.reload});
  final BeautyApi api;
  final Appointment visit;
  final Future<void> Function() reload;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final muted = t.bodySmall?.copyWith(color: z.muted);
    final when = '${clock(visit.start)} · ${MaterialLocalizations.of(context).formatShortMonthDay(visit.start)}';
    return BizCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        key: Key('booking-${visit.id}'),
        onTap: () async {
          await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookingScreen(api: api, id: visit.id)));
          await reload();
        },
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Row(children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: z.primaryContainer, borderRadius: BorderRadius.circular(14)),
              child: Icon(Icons.content_cut, color: z.primary, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(visit.number, style: muted)),
                  BizChip(s['s_${visit.status}'], statusColors(context, visit.status)),
                ]),
                Text(visit.fullTitle,
                    maxLines: 2, overflow: TextOverflow.ellipsis, style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                Text([?visit.clientName, when].join(' · '), style: muted),
                const SizedBox(height: ZSpace.xs),
                Row(children: [
                  Text(visitPrice(s, visit.priceFrom && visit.agreedPrice == null, visit.payable),
                      style: t.titleSmall?.copyWith(fontWeight: FontWeight.w800, color: z.primary)),
                  const SizedBox(width: ZSpace.sm),
                  Expanded(
                    child: Text(visit.specialistName ?? s['noMaster'],
                        textAlign: TextAlign.end, maxLines: 1, overflow: TextOverflow.ellipsis, style: muted),
                  ),
                ]),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
