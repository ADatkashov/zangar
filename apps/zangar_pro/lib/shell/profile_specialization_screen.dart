import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../ui/pro_chrome.dart';
import '../ui/strings.dart';
import 'profile_me_screen.dart';

String _experienceLabel(Strings s, int n) {
  final word = switch (s.lang) {
    'ru' =>
      n == 1
          ? s['experienceOne']
          : (n % 10 >= 2 && n % 10 <= 4 && !(n % 100 >= 12 && n % 100 <= 14))
          ? s['experienceFew']
          : s['experienceMany'],
    _ => n == 1 ? s['experienceOne'] : s['experienceMany'],
  };
  return '$n $word';
}

Widget _factRow(
  BuildContext context,
  IconData icon,
  String label,
  String value,
) {
  final t = Theme.of(context).textTheme;
  final z = ZangarColors.of(context);
  return Row(
    children: [
      Icon(icon, color: z.primary, size: 24),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: t.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: z.ink,
              ),
            ),
            Text(value, style: t.bodyMedium?.copyWith(color: z.muted)),
          ],
        ),
      ),
    ],
  );
}

/// Ref 69 composition with the contract's real fields only: the specialty lines and
/// experience the company set on the specialist record, plus verification. Category
/// chips, skills, qualification/about blocks and every edit/save affordance from the
/// mock have no Pro contract fields and are not faked.
class ProfileSpecializationScreen extends StatelessWidget {
  const ProfileSpecializationScreen({super.key, required this.api});

  final JobsApi api;

  @override
  Widget build(BuildContext context) {
    return ProfileMeScreen(
      api: api,
      titleKey: 'specialization',
      builder: (context, me) {
        final s = Strings.of(context);
        final t = Theme.of(context).textTheme;
        final z = ZangarColors.of(context);
        final dark = Theme.of(context).brightness == Brightness.dark;
        final specialty = me.specialtyFor(s.lang);
        return [
          if (specialty != null && specialty.isNotEmpty)
            ZCard(
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: ProPalette.tile(dark),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.handyman_outlined,
                      color: z.primary,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          specialty,
                          style: t.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          s['mainSpecialization'],
                          style: t.bodyMedium?.copyWith(color: z.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          if (me.experienceYears != null) ...[
            const SizedBox(height: ZSpace.md),
            ZCard(
              child: _factRow(
                context,
                Icons.work_outline,
                s['experienceTitle'],
                _experienceLabel(s, me.experienceYears!),
              ),
            ),
          ],
          if (me.verified) ...[
            const SizedBox(height: ZSpace.md),
            ZCard(
              child: _factRow(
                context,
                Icons.verified_user_outlined,
                s['verificationTitle'],
                s['verifiedYes'],
              ),
            ),
          ],
          const SizedBox(height: ZSpace.md),
          ZCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, color: z.muted),
                const SizedBox(width: ZSpace.sm),
                Expanded(child: Text(s['specNote'])),
              ],
            ),
          ),
        ];
      },
    );
  }
}
