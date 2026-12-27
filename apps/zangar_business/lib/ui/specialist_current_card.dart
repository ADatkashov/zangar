import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'biz_colors.dart';
import 'strings.dart';

/// Ref 22 «Текущий мастер»: who is being replaced, with a shortcut that selects the first free colleague.
class SpecialistCurrentCard extends StatelessWidget {
  const SpecialistCurrentCard({super.key, required this.name, required this.avatar, required this.rating, required this.onReplace});
  final String name;
  final Widget avatar;
  final Widget rating;
  final VoidCallback onReplace;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final dark = theme.brightness == Brightness.dark;
    final replace = FilledButton.icon(
      key: const Key('pick-current-replace'),
      onPressed: onReplace,
      // The theme stretches buttons to the full width, which a Row cannot give.
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 44),
        backgroundColor: dark ? BizColors.brandSurfaceDark : BizColors.brandSurface,
        foregroundColor: dark ? const Color(0xFFCDB8FF) : BizColors.brand,
        padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.xs),
      ),
      icon: const Icon(Icons.swap_horiz, size: 18),
      label: Text(s['replaceShort']),
    );
    final identity = Row(
      children: [
        avatar,
        const SizedBox(width: ZSpace.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, key: const Key('pick-current-name'), maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              rating,
              Row(
                children: [
                  Container(width: 8, height: 8, decoration: const BoxDecoration(shape: BoxShape.circle, color: BizColors.successStrong)),
                  const SizedBox(width: 6),
                  Flexible(child: Text(s['pickInWork'], maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall?.copyWith(color: colors.muted))),
                ],
              ),
            ],
          ),
        ),
      ],
    );
    final stacked = MediaQuery.textScalerOf(context).scale(16) > 20 || MediaQuery.sizeOf(context).width < 360;
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.md),
      child: ZCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(s['currentMaster'], style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: ZSpace.sm),
            if (stacked) ...[
              identity,
              const SizedBox(height: ZSpace.sm),
              replace,
            ] else
              Row(children: [Expanded(child: identity), const SizedBox(width: ZSpace.sm), replace]),
          ],
        ),
      ),
    );
  }
}
