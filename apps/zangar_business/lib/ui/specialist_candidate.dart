import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'specialist_day.dart';
import 'specialist_presentation.dart';
import 'strings.dart';

/// One candidate of the specialist sheet: the free or busy state and the day of the order as a bar.
class SpecialistCandidate extends StatelessWidget {
  const SpecialistCandidate({
    super.key,
    required this.person,
    required this.days,
    required this.selected,
    required this.busy,
    required this.outsideSchedule,
    required this.onTap,
  });

  final Specialist person;
  final SpecialistDays days;
  final bool selected;
  final bool busy;
  final bool outsideSchedule;

  /// Null while this person cannot be picked.
  final VoidCallback? onTap;

  (String, Color) _state(Strings s, ZV31 z) {
    if (outsideSchedule) return (s['specialistOutsideSchedule'], z.warningFg);
    final until = days.busyUntil[person.id];
    if (until != null) {
      final time = '${until.hour.toString().padLeft(2, '0')}:${until.minute.toString().padLeft(2, '0')}';
      return (s['pickBusyUntil'].replaceAll('{time}', time), z.warningFg);
    }
    if (!person.available) return (s['offShift'], z.warningFg);
    final count = days.on(person.id).length;
    final free = s['pickFree'];
    return (count == 0 ? free : '$free · ${s['pickOrdersThatDay'].replaceAll('{n}', '$count ${activityOrdersWord(s, count)}')}', z.inkMuted);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final (state, stateColor) = _state(s, z);
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.sm),
      child: Semantics(
        selected: selected,
        enabled: !busy,
        button: true,
        child: MergeSemantics(
          child: Material(
            key: Key('pick-${person.id}'),
            color: selected ? z.primarySoft : z.surface,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: selected ? z.primary : z.divider, width: selected ? 1.6 : 1)),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(children: [
                  Row(children: [
                    Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: selected ? z.surface : z.primarySoft, shape: BoxShape.circle),
                      child: ExcludeSemantics(
                        child: Text(specialistInitials(person.name), textScaler: TextScaler.noScaling, style: ZV31Text.subtitle.copyWith(color: z.onPrimarySoft)),
                      ),
                    ),
                    const SizedBox(width: ZSpace.sm),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(person.name, style: ZV31Text.subtitle.copyWith(color: z.ink)),
                        Text(state, style: ZV31Text.body.copyWith(color: stateColor)),
                        if (!person.linked) Text(s['notLinked'], style: ZV31Text.body.copyWith(color: z.inkMuted)),
                      ]),
                    ),
                    const SizedBox(width: ZSpace.xs),
                    Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off, color: selected ? z.primary : (busy ? z.divider : z.inkMuted)),
                  ]),
                  const SizedBox(height: 12),
                  ExcludeSemantics(child: SpecialistDayBar(days: days, specialistId: person.id)),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
