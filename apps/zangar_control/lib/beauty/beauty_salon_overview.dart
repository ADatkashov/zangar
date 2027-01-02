import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/amount_format.dart';
import '../ui/people_v31.dart';
import '../ui/strings.dart';
import 'beauty_labels.dart';
import 'beauty_salon_panel.dart';

/// The working hours of [weekday] (1 = Monday), or the day off.
String beautyHours(Strings s, ControlSalonDetail data, int weekday) {
  final day = data.schedule.where((d) => d.weekday == weekday).firstOrNull;
  return day == null ? s['beautyDayOff'] : '${day.start}–${day.end}';
}

/// Overview tab of a salon (V3.1 127:247831). Figures are all-time counts (the API has no period); the profile has no
/// coordinates, and of the cabinet accounts the API gives only their number.
class BeautySalonOverview extends StatelessWidget {
  const BeautySalonOverview({super.key, required this.data, required this.city});
  final ControlSalonDetail data;
  final String city;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final profile = _card(context, s['beautyProfile'], [
      (s['beautyCity'], city),
      (s['beautyAddress'], data.salon.address ?? '—'),
      (s['beautyTimezone'], data.salon.timezone),
      (s['beautyMembers'], '${data.members}'),
    ]);
    final hours = _card(context, s['beautyHours'], [
      for (var weekday = 1; weekday <= 7; weekday++) (s['beautyDay$weekday'], beautyHours(s, data, weekday)),
    ], note: s['beautyHoursNote']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PKpiRow(
          tiles: [
            PKpi(
              key: const Key('beauty-salon-appointments-kpi'),
              label: s['beautyAllAppointments'],
              value: groupAmount(data.appointments),
            ),
            PKpi(
              key: const Key('beauty-salon-completed'),
              label: s['beautyStatus_completed'],
              value: groupAmount(data.byStatus['completed'] ?? 0),
            ),
            PKpi(
              key: const Key('beauty-salon-rating'),
              label: s['beautyRating'],
              value: data.ratingCount == 0 ? '—' : beautyRating(s, data.ratingAverage!),
              hint: '${s['beautyReviewsCount']}: ${data.ratingCount}',
            ),
            PKpi(key: const Key('beauty-salon-masters'), label: s['beautyAccepting'], value: acceptingOf(s, data)),
          ],
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, bounds) => bounds.maxWidth < 760
              ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [profile, const SizedBox(height: 16), hours])
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [Expanded(flex: 5, child: profile), const SizedBox(width: 16), Expanded(flex: 3, child: hours)],
                ),
        ),
      ],
    );
  }

  Widget _card(BuildContext context, String title, List<(String, String)> rows, {String? note}) {
    final z = ZV31.of(context);
    return PCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: ZV31Text.subtitle.copyWith(color: z.ink)),
          for (final row in rows) PLine(row.$1, row.$2),
          if (note != null) Text(note, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
        ],
      ),
    );
  }
}
