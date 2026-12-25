import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'biz_colors.dart';
import 'strings.dart';

import 'specialist_presentation.dart';

class ActivityIdentityCard extends StatelessWidget {
  const ActivityIdentityCard({super.key, required this.specialist, required this.schedule});
  final Specialist specialist;
  final List<WorkDay>? schedule;
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final (range, uniform) = specialistScheduleParts(s, schedule);
    final hours = uniform ?? '—';
    final specialty = specialist.specialtyFor(s.lang);
    final avatar = CircleAvatar(
      radius: 40,
      backgroundColor: dark ? BizColors.brandSurfaceDark : BizColors.brandAvatar,
      child: Text(
        specialistInitials(specialist.name),
        style: theme.textTheme.titleLarge?.copyWith(color: BizColors.brand, fontWeight: FontWeight.w800),
      ),
    );
    final identity = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          specialist.name,
          key: const Key('activity-identity-name'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
        if (specialty != null)
          Text(
            specialty,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
          ),
        const SizedBox(height: ZSpace.xs),
        // Ref 53 identity pill: mint with a green dot while active.
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: specialist.active ? BizColors.successSurface : colors.skeleton,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: specialist.active ? BizColors.successStrong : colors.muted,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                specialist.active ? s['employeeActive'] : s['inactive'],
                style: theme.textTheme.bodySmall?.copyWith(
                  color: specialist.active ? BizColors.success : colors.muted,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
    final scheduleBox = Container(
      key: const Key('activity-schedule-card'),
      padding: const EdgeInsets.all(ZSpace.sm),
      decoration: BoxDecoration(
        color: dark ? BizColors.brandSurfaceDark : const Color(0xFFF4F1FE),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: dark ? const Color(0xFF4A3A7A) : const Color(0xFFDDD3F8)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.calendar_month_outlined, color: BizColors.brand, size: 22),
          const SizedBox(width: ZSpace.xs),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s['activityScheduleShort'], style: theme.textTheme.bodySmall?.copyWith(color: colors.muted)),
              Text(range, key: const Key('activity-schedule-range'), style: theme.textTheme.bodyMedium),
              Text(hours, key: const Key('activity-schedule-hours'), style: theme.textTheme.bodyMedium),
            ],
          ),
        ],
      ),
    );
    return ZCard(
      key: const Key('activity-identity'),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Narrow widths (320dp, 200% text): the schedule box stacks below the
          // identity row instead of squeezing the status badge (ref 53 keeps
          // the side-by-side card only where it fits).
          if (constraints.maxWidth < 340) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    avatar,
                    const SizedBox(width: ZSpace.md),
                    Expanded(child: identity),
                  ],
                ),
                const SizedBox(height: ZSpace.sm),
                scheduleBox,
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              avatar,
              const SizedBox(width: ZSpace.md),
              Expanded(child: identity),
              const SizedBox(width: ZSpace.sm),
              scheduleBox,
            ],
          );
        },
      ),
    );
  }
}
