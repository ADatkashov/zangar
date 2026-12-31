import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'strings.dart';
import 'today_job_card.dart' show clockOf;

/// «Today, 14:00», or the day itself.
String jobWhen(Strings s, DateTime slot) {
  final now = CityTime.now();
  final today = slot.year == now.year && slot.month == now.month && slot.day == now.day;
  return '${today ? s['todaySection'] : formatDayLong(s.lang, slot)}, ${clockOf(slot)}';
}

class JobChip extends StatelessWidget {
  const JobChip({super.key, required this.label, this.icon = Icons.info_outline, this.quiet = false});
  final String label;
  final IconData icon;

  /// Grey instead of the brand colour, for a finished matter.
  final bool quiet;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: z.neutral.bg, borderRadius: BorderRadius.circular(8)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: quiet ? z.muted : z.primary),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: quiet ? z.muted : z.primary),
            ),
          ),
        ],
      ),
    );
  }
}

/// An icon tile with a line and a quieter one under it; a chevron when it opens something.
class JobFact extends StatelessWidget {
  const JobFact({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.titleKey,
    this.subtitleKey,
    this.onTap,
    this.action,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final Key? titleKey;
  final Key? subtitleKey;
  final VoidCallback? onTap;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: z.neutral.bg, borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, size: 20, color: z.ink),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    key: titleKey,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: z.ink),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      key: subtitleKey,
                      style: TextStyle(fontSize: 13, color: z.muted),
                    ),
                ],
              ),
            ),
            ?action,
            if (onTap != null) Icon(Icons.chevron_right, color: z.muted),
          ],
        ),
      ),
    );
  }
}
