import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/amount_format.dart';
import '../ui/control_palette.dart';
import '../ui/section_layout.dart';
import '../ui/strings.dart';
import 'beauty_kit.dart';

/// Overview tab of a salon. Figures are all-time counts (the API has no period), and the profile has no coordinates,
/// owner or commission.
class BeautySalonOverview extends StatelessWidget {
  const BeautySalonOverview({super.key, required this.data, required this.city});
  final ControlSalonDetail data;
  final String city;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final completed = data.byStatus['completed'] ?? 0;
    final accepting = data.specialists.where((m) => m.active && m.available && !m.suspended).length;
    final profile = _card(context, s['beautyProfile'], [
      (s['beautyCity'], city),
      (s['beautyAddress'], data.salon.address ?? '—'),
      (s['beautyTimezone'], data.salon.timezone),
      (s['beautyMembers'], '${data.members}'),
    ]);
    final days = {for (final d in data.schedule) d.weekday: d};
    final hours = _card(context, s['beautyHours'], [
      for (var weekday = 1; weekday <= 7; weekday++)
        (s['beautyDay$weekday'], days[weekday] == null ? s['beautyDayOff'] : '${days[weekday]!.start} – ${days[weekday]!.end}'),
    ], note: s['beautyHoursNote']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KpiStrip(
          children: [
            zKpiTile(context, 'beauty-salon-appointments-kpi', s['beautyAllAppointments'], groupAmount(data.appointments),
                Icons.event_outlined, controlViolet),
            zKpiTile(context, 'beauty-salon-completed', s['beautyStatus_completed'], groupAmount(completed), Icons.check,
                controlViolet,
                note: data.appointments == 0 ? null : '${(completed * 100 / data.appointments).round()}%'),
            zKpiTile(context, 'beauty-salon-rating', s['beautyRating'],
                data.ratingCount == 0 ? '—' : data.ratingAverage!.toStringAsFixed(1), Icons.star_outline, controlViolet,
                note: '${s['beautyReviewsCount']}: ${data.ratingCount}'),
            zKpiTile(context, 'beauty-salon-masters', s['beautyMasters'], '${data.specialists.length}', Icons.badge_outlined,
                controlViolet, note: '${s['beautyAccepting']}: $accepting'),
          ],
        ),
        const SizedBox(height: ZSpace.md),
        if (isCompactWidth(context)) ...[
          profile,
          const SizedBox(height: ZSpace.md),
          hours,
        ] else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Expanded(child: profile), const SizedBox(width: ZSpace.md), Expanded(child: hours)],
          ),
      ],
    );
  }

  Widget _card(BuildContext context, String title, List<(String, String)> rows, {String? note}) => ZCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: ZSpace.sm),
            for (final (i, row) in rows.indexed) ...[
              if (i > 0) const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: ZSpace.sm),
                child: Row(
                  children: [
                    Text(row.$1, style: mutedStyle(context)),
                    const SizedBox(width: ZSpace.sm),
                    Expanded(child: Text(row.$2, textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w600))),
                  ],
                ),
              ),
            ],
            if (note != null) Text(note, style: mutedStyle(context)),
          ],
        ),
      );
}
