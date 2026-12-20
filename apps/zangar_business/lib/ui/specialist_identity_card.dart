import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'strings.dart';

class SpecialistIdentityCard extends StatelessWidget {
  const SpecialistIdentityCard({super.key, required this.specialist});
  final Specialist specialist;

  String get _initials {
    final parts = specialist.name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return parts.take(2).map((p) => String.fromCharCode(p.runes.first).toUpperCase()).join();
  }

  @override
  Widget build(BuildContext context) {
    final existing = specialist;
    final activeOn = existing.active && existing.available;
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final theme = Theme.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ZCard(
      child: Row(
        children: [
          Container(
            width: 64,
            height: 64,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: dark ? const Color(0xFF2E2350) : const Color(0xFFEAE3FC),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              _initials,
              style: theme.textTheme.headlineSmall?.copyWith(color: const Color(0xFF7025EF), fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(width: ZSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  existing.name,
                  key: const Key('specialist-form-name'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
                if (existing.specialtyFor(s.lang) != null)
                  Text(
                    existing.specialtyFor(s.lang)!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(color: z.muted),
                  ),
                const SizedBox(height: ZSpace.xs),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: activeOn ? const Color(0xFFD9FBE7) : z.skeleton,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: activeOn ? const Color(0xFF16A34A) : z.muted),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          !existing.active
                              ? s['inactive']
                              : existing.available
                              ? s['employeeActive']
                              : s['offShift'],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: activeOn ? const Color(0xFF067647) : z.muted,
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
    );
  }
}
