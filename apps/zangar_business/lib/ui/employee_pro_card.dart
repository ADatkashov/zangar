import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'biz_colors.dart';
import 'employee_card.dart';
import 'strings.dart';

/// ZANGAR Pro link state on the profile; opens the linking screen (ref 66).
class EmployeeProCard extends StatelessWidget {
  const EmployeeProCard({super.key, required this.specialist, required this.onTap});

  final Specialist specialist;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final linked = specialist.linked;
    final tone = linked ? BizColors.success : colors.muted;
    return GestureDetector(
      key: const Key('employee-pro-card'),
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: EmployeeCard(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: theme.brightness == Brightness.dark ? BizColors.brandSurfaceDark : BizColors.brandSurface,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.smartphone_outlined, color: BizColors.brand, size: 22),
            ),
            const SizedBox(width: ZSpace.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s['linkStatusTitle'], style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  if (!linked) Text(s['linkHint'], style: theme.textTheme.bodySmall?.copyWith(color: colors.muted)),
                ],
              ),
            ),
            const SizedBox(width: ZSpace.sm),
            Container(
              key: const Key('employee-link-pill'),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: linked ? BizColors.successSurface : colors.skeleton,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(linked ? Icons.check_circle : Icons.info_outline, size: 13, color: tone),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      linked ? s['linked'] : s['notLinked'],
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: tone, fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
