import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../ui/pro_chrome.dart';
import '../ui/strings.dart';
import 'profile_me_screen.dart';

/// Company page (ref 68): the company the specialist belongs to, read-only.
class ProfileCompanyScreen extends StatelessWidget {
  const ProfileCompanyScreen({super.key, required this.api});

  final JobsApi api;

  @override
  Widget build(BuildContext context) {
    return ProfileMeScreen(
      api: api,
      titleKey: 'companyInfo',
      builder: (context, me) {
        final s = Strings.of(context);
        final t = Theme.of(context).textTheme;
        final z = ZangarColors.of(context);
        return [
          // Ref 68 hero: mint card with the company mark, name and the
          // connected pill. Requisites/contacts from the mock are not in
          // the Pro contract (/pro/me carries the partner name only).
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: ProPalette.tile(
                Theme.of(context).brightness == Brightness.dark,
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: z.card,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(Icons.home_outlined, color: z.primary, size: 36),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        me.partnerName,
                        key: const Key('company-name'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: z.primary,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.check,
                              color: Colors.white,
                              size: 14,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                s['companyLinkedShort'],
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12.5,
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
                // Ref 68 decorative skyline.
                ExcludeSemantics(
                  child: Icon(
                    Icons.location_city_outlined,
                    color: z.primary.withValues(alpha: 0.18),
                    size: 56,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          ZCard(
            child: Row(
              children: [
                Icon(Icons.apartment_outlined, color: z.primary, size: 24),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s['companyNameLabel'],
                        style: t.bodySmall?.copyWith(color: z.muted),
                      ),
                      Text(
                        me.partnerName,
                        style: t.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          Text(
            s['companyManagedNote'],
            style: t.bodyMedium?.copyWith(color: z.muted),
          ),
        ];
      },
    );
  }
}
