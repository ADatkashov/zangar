import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'biz_colors.dart';
import 'strings.dart';
import 'specialist_presentation.dart';

class EmployeeScheduleCard extends StatelessWidget {
  const EmployeeScheduleCard({super.key, required this.days, required this.onOpen});
  final List<WorkDay>? days;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final subtitle = specialistScheduleLabel(s, days);
    final theme = Theme.of(context);
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.md),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: z.card,
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [BoxShadow(color: BizColors.shadow, blurRadius: 16, offset: Offset(0, 4))],
        ),
        child: InkWell(
          key: const Key('employee-row-schedule'),
          borderRadius: BorderRadius.circular(20),
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(color: BizColors.brandTrack, borderRadius: BorderRadius.circular(14)),
                  child: const Icon(Icons.calendar_month_outlined, color: BizColors.brand),
                ),
                const SizedBox(width: ZSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s['workScheduleTitle'], style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                      if (subtitle != null)
                        Text(
                          subtitle,
                          key: const Key('employee-row-schedule-sub'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium,
                        ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: BizColors.brand),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
