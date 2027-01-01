import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/amount_format.dart';
import '../ui/people_v31.dart';
import '../ui/strings.dart';

/// Overview tab of a salon (V3.1 127:247831). Figures are all-time counts (the API has no period); the profile has no
/// coordinates, and of the cabinet accounts the API gives only their number.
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
        (s['beautyDay$weekday'], days[weekday] == null ? s['beautyDayOff'] : '${days[weekday]!.start}–${days[weekday]!.end}'),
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
            PKpi(key: const Key('beauty-salon-completed'), label: s['beautyStatus_completed'], value: groupAmount(completed)),
            PKpi(
              key: const Key('beauty-salon-rating'),
              label: s['beautyRating'],
              value: data.ratingCount == 0 ? '—' : data.ratingAverage!.toStringAsFixed(1),
              hint: '${s['beautyReviewsCount']}: ${data.ratingCount}',
            ),
            PKpi(
              key: const Key('beauty-salon-masters'),
              label: s['beautyAccepting'],
              value: '$accepting ${s['beautyOf']} ${data.specialists.length}',
            ),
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
