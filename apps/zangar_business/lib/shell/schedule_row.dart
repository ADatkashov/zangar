import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../ui/biz_colors.dart';
import '../ui/strings.dart';
import 'ref_card.dart';
import 'schedule_format.dart';

/// «График работы» row from the partner schedule; failures hide the row (the address
/// section above still renders).
class ScheduleRow extends StatelessWidget {
  const ScheduleRow({super.key, required this.week, required this.onTap});
  final Future<List<WorkDay>> week;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    return FutureBuilder<List<WorkDay>>(
      future: week,
      builder: (context, snapshot) {
        final days = snapshot.data;
        if (days == null || days.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: ZSpace.md),
          child: RefCard(
            padding: EdgeInsets.zero,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.sm),
                child: Row(children: [
                  const Icon(Icons.calendar_month_outlined, color: BizColors.brand, size: 26),
                  const SizedBox(width: ZSpace.sm),
                  Flexible(
                    flex: 0,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 150),
                      child: Text(s['scheduleTitle'], maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodyLarge),
                    ),
                  ),
                  const SizedBox(width: ZSpace.sm),
                  Expanded(
                    child: Text(
                      formatSchedule(s, days),
                      key: const Key('company-row-schedule'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: t.bodyLarge,
                    ),
                  ),
                  if (onTap != null) ...[
                    const SizedBox(width: ZSpace.xs),
                    const Icon(Icons.chevron_right, color: BizColors.brand, size: 24),
                  ],
                ]),
              ),
            ),
          ),
        );
      },
    );
  }
}
