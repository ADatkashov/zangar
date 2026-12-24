import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'employee_card.dart';
import 'specialist_presentation.dart';
import 'strings.dart';

class EmployeeProfileCard extends StatelessWidget {
  const EmployeeProfileCard({super.key, required this.specialist, required this.stats, this.showContacts = true});
  final bool showContacts;
  final Specialist specialist;
  final SpecialistStats? stats;
  Widget _contactChips(BuildContext context, Strings s) {
    final theme = Theme.of(context);
    final z = ZangarColors.of(context);
    Widget chip(IconData icon, String text, {Widget? trailing, Key? key, Key? textKey}) => Expanded(
      child: Container(
        key: key,
        padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm, vertical: 12),
        decoration: BoxDecoration(color: const Color(0xFFF1EEFB), borderRadius: BorderRadius.circular(16)),
        child: Row(
          children: [
            Icon(icon, size: 22, color: const Color(0xFF7025EF)),
            const SizedBox(width: ZSpace.sm),
            Flexible(
              child: Text(
                text,
                key: textKey,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(color: z.ink),
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 4), trailing],
          ],
        ),
      ),
    );
    return Row(
      children: [
        if (specialist.phone != null) ...[
          chip(
            Icons.phone_outlined,
            specialist.phone!,
            key: const Key('employee-phone-chip'),
            textKey: const Key('employee-phone'),
          ),
          const SizedBox(width: ZSpace.sm),
        ],
        chip(
          Icons.smartphone_outlined,
          s['teamInPro'],
          key: const Key('employee-pro-chip'),
          trailing: Icon(
            specialist.linked ? Icons.check_circle : Icons.info_outline,
            size: 20,
            color: specialist.linked ? const Color(0xFF16A34A) : z.muted,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    return EmployeeCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 96,
                height: 96,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF2E2350) : const Color(0xFFEAE3FC),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Text(
                  specialistInitials(specialist.name),
                  style: theme.textTheme.headlineMedium?.copyWith(color: const Color(0xFF7025EF), fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: ZSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      specialist.name,
                      key: const Key('employee-name'),
                      style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    if (specialist.specialtyFor(s.lang) != null) ...[
                      const SizedBox(height: ZSpace.xs),
                      Text(
                        specialist.specialtyFor(s.lang)!,
                        key: const Key('employee-specialty'),
                        style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted),
                      ),
                    ],
                    // Ref 49: phone lives only in the contact chip below and
                    // experience only in the «Основная информация» row subtitle.
                    if (stats?.ratingAvg != null) ...[
                      const SizedBox(height: ZSpace.xs),
                      Row(
                        children: [
                          const Icon(Icons.star_rounded, size: 20, color: Color(0xFFFFB400)),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              '${stats!.ratingAvg!.toStringAsFixed(1).replaceAll('.', s.lang == 'en' ? '.' : ',')} (${stats!.publishedReviews})',
                              key: const Key('employee-rating'),
                              style: theme.textTheme.bodyMedium,
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: ZSpace.sm),
                    // Ref 49 pill: mint «Активен» while active and on shift; an
                    // active but off-shift specialist honestly reads «Не на смене»
                    // instead of looking available for assignment.
                    Container(
                      key: const Key('employee-activity-pill'),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: specialist.active && specialist.available ? const Color(0xFFD9FBE7) : colors.skeleton,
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
                              color: specialist.active && specialist.available ? const Color(0xFF16A34A) : colors.muted,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              !specialist.active
                                  ? s['inactive']
                                  : specialist.available
                                  ? s['employeeActive']
                                  : s['offShift'],
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: specialist.active && specialist.available ? const Color(0xFF067647) : colors.muted,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (showContacts) ...[const SizedBox(height: ZSpace.md), _contactChips(context, s)],
        ],
      ),
    );
  }
}
