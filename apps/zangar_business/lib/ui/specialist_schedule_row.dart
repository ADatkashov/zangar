import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'biz_colors.dart';
import 'specialist_presentation.dart';
import 'strings.dart';

/// Refs 50/68 «График работы»: title over a field-like row that opens the
/// specialist's schedule editor.
class SpecialistScheduleRow extends StatelessWidget {
  const SpecialistScheduleRow({super.key, required this.days, required this.onTap});
  final List<WorkDay>? days;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return ZCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.schedule_outlined, color: BizColors.brand),
              const SizedBox(width: ZSpace.sm),
              Expanded(child: Text(s['workScheduleTitle'], style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800))),
            ],
          ),
          const SizedBox(height: ZSpace.sm),
          Material(
            color: dark ? BizColors.brandPanelDark : BizColors.brandSurface,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              key: const Key('specialist-form-schedule'),
              borderRadius: BorderRadius.circular(16),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(ZSpace.md),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        specialistScheduleLabel(s, days) ?? '—',
                        key: const Key('specialist-form-schedule-value'),
                        style: theme.textTheme.bodyLarge,
                      ),
                    ),
                    Icon(Icons.chevron_right, color: z.muted),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
