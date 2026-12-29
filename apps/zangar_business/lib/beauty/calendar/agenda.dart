import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../beauty_kit.dart';
import '../beauty_strings.dart';

/// The day as a timeline of bookings and breaks, earliest first.
class Agenda extends StatelessWidget {
  const Agenda({super.key, required this.visits, required this.away, required this.open});
  final List<Appointment> visits;
  final List<(String, TimeOff)> away;
  final ValueChanged<Appointment> open;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    final muted = t.bodySmall?.copyWith(color: z.muted);
    final entries = <(DateTime, Widget)>[
      for (final v in visits)
        (
          v.start,
          _Entry(
            key: Key('agenda-${v.id}'),
            accent: beautyAccentLine,
            onTap: () => open(v),
            children: [
              Text(v.fullTitle, style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              Text([?v.clientName, v.specialistName ?? s['noMaster']].join(' · '), style: muted),
              const SizedBox(height: 6),
              BeautyChip(s['s_${v.status}'], statusColors(context, v.status)),
            ],
          )
        ),
      for (final (name, off) in away)
        (
          off.from,
          _Entry(
            key: Key('away-${off.id}'),
            accent: z.muted,
            children: [
              Text(off.reason ?? s['absence'], style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              Text('$name · ${clock(off.from)}–${clock(off.to)}', style: muted),
            ],
          )
        ),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    if (entries.isEmpty) return SizedBox(height: 200, child: ZEmptyState(title: s['noBookings']));
    return Column(children: [
      for (final (at, entry) in entries)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 48, child: Padding(padding: const EdgeInsets.only(top: 12), child: Text(clock(at), style: muted))),
            Expanded(child: entry),
          ]),
        ),
    ]);
  }
}

class _Entry extends StatelessWidget {
  const _Entry({super.key, required this.accent, required this.children, this.onTap});
  final Color accent;
  final List<Widget> children;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => BeautyCard(
        padding: EdgeInsets.zero,
        child: InkWell(
          onTap: onTap,
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(border: Border(left: BorderSide(color: accent, width: 3))),
            padding: const EdgeInsets.all(13),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
          ),
        ),
      );
}
