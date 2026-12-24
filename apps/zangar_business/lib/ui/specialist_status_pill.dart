import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'strings.dart';

/// Ref 47 team status: a dot pill, green for active, orange for off shift, grey for inactive.
/// The label always names the state, so colour never carries it alone.
class SpecialistStatusPill extends StatelessWidget {
  const SpecialistStatusPill({super.key, required this.person});

  final Specialist person;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final (colors, label) = !person.active
        ? (z.neutral, s['teamStInactive'])
        : person.available
        ? (z.success, s['teamStActive'])
        : (z.pending, s['offShift']);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: colors.bg, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: Container(width: 9, height: 9, decoration: BoxDecoration(color: colors.fg, shape: BoxShape.circle)),
          ),
          const SizedBox(width: 6),
          Text(label, style: TextStyle(color: colors.fg, fontSize: 13, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
