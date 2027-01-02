import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'booking_screen.dart';

/// One booking in a list: time, service, specialist and client, status. Opens the booking and reloads afterwards. The
/// client appears only when the server sends the name; number and price stay as a third line.
class BookingRow extends StatelessWidget {
  const BookingRow({super.key, required this.api, required this.visit, required this.reload, this.showDate = false});
  final BeautyApi api;
  final Appointment visit;
  final Future<void> Function() reload;

  /// True where the list mixes days.
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final z = ZV31.of(context);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    final tag = salonTag(context, visit.status);
    // The long waiting label sits under the text; short ones on the right.
    final below = visit.status == 'pending' || MediaQuery.textScalerOf(context).scale(1) > 1.3;
    return InkWell(
      key: Key('booking-${visit.id}'),
      onTap: () async {
        await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookingScreen(api: api, id: visit.id)));
        await reload();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 60),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(clock(visit.start), style: ZV31Text.subtitle.copyWith(color: z.ink)),
              if (showDate) Text(MaterialLocalizations.of(context).formatShortMonthDay(visit.start), style: muted),
            ]),
          ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(visit.fullTitle, style: ZV31Text.subtitle.copyWith(color: z.ink)),
              Text([visit.specialistName ?? s['noMaster'], ?visit.clientName].join(' · '), style: muted),
              Text('${visit.number} · ${visitPrice(s, visit.priceFrom && visit.agreedPrice == null, visit.payable)}',
                  style: muted),
              if (below) Padding(padding: const EdgeInsets.only(top: 4), child: tag),
            ]),
          ),
          if (!below) Padding(padding: const EdgeInsets.only(left: 8), child: tag),
        ]),
      ),
    );
  }
}
