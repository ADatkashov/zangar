import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'booking_screen.dart';

/// One booking in a list, as in the V3.1 salon rows: time, service, specialist and client, status. A standing booking
/// nobody takes yet says "assign". Opens the booking and reloads afterwards. The client appears only when the server
/// sends the name.
class BookingRow extends StatelessWidget {
  const BookingRow({super.key, required this.api, required this.visit, required this.reload});
  final BeautyApi api;
  final Appointment visit;
  final Future<void> Function() reload;

  static const _standing = {'confirmed', 'assigned', 'accepted', 'in_progress'};

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final z = ZV31.of(context);
    final tag = visit.specialistId == null && _standing.contains(visit.status)
        ? ZV31StatusTag(s['assign'], tone: ZV31Tone.warning)
        : salonTag(context, visit.status);
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    // The long waiting label sits under the text; short ones on the right.
    final below = visit.status == 'pending' || large;
    final lines = large ? null : 1;
    final overflow = large ? null : TextOverflow.ellipsis;
    return InkWell(
      key: Key('booking-${visit.id}'),
      onTap: () async {
        await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookingScreen(api: api, id: visit.id)));
        await reload();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(spacing: 12, children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 48),
            child: Text(clock(visit.start), style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
          ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
              Text(visit.fullTitle, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
              Text([visit.specialistName ?? s['unassigned'], ?visit.clientName].join(' · '),
                  maxLines: lines, overflow: overflow, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
              if (below) Padding(padding: const EdgeInsets.only(top: 2), child: tag),
            ]),
          ),
          if (!below) tag,
        ]),
      ),
    );
  }
}
