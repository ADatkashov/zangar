import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../beauty_kit.dart';
import '../beauty_strings.dart';
import '../booking_row.dart';
import 'free_windows.dart';

/// The day under the lanes: bookings, absences and free windows, earliest first.
class Agenda extends StatelessWidget {
  const Agenda({super.key, required this.api, required this.visits, required this.away, required this.free,
      required this.reload, required this.openFree});
  final BeautyApi api;
  final List<Appointment> visits;
  final List<(String, TimeOff)> away;
  final List<(Specialist, Span)> free;
  final Future<void> Function() reload;
  final void Function(Specialist, Span) openFree;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    Widget line(DateTime at, String title, String subtitle, {Key? key, VoidCallback? onTap}) {
      final z = ZV31.of(context);
      return InkWell(
        key: key,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 60),
              child: Text(clock(at), style: ZV31Text.subtitle.copyWith(color: z.ink)),
            ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: ZV31Text.subtitle.copyWith(color: z.ink)),
                Text(subtitle, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
              ]),
            ),
          ]),
        ),
      );
    }

    final entries = <(DateTime, Widget)>[
      for (final v in visits)
        (v.start, KeyedSubtree(key: Key('agenda-${v.id}'), child: BookingRow(api: api, visit: v, reload: reload))),
      for (final (name, off) in away)
        (
          off.from,
          line(off.from, off.reason ?? s['absence'], '$name · ${clock(off.from)}–${clock(off.to)}', key: Key('away-${off.id}'))
        ),
      for (final (master, span) in free)
        (
          span.from,
          line(span.from, s['freeWindow'], '${master.name} · ${clock(span.from)}–${clock(span.to)}',
              key: Key('free-${master.id}-${clock(span.from)}'), onTap: () => openFree(master, span))
        ),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    if (entries.isEmpty) {
      return Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Text(s['noBookings'], textAlign: TextAlign.center));
    }
    return SalonDivided([for (final (_, entry) in entries) entry]);
  }
}
