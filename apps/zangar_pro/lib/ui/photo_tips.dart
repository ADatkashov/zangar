import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'strings.dart';

/// «Рекомендации по фото» (ref 46), shown before the first photo of the kind.
class PhotoTips extends StatelessWidget {
  const PhotoTips({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: ZSpace.md),
        Text(
          s['photoTipsTitle'],
          style: TextStyle(
            fontFamily: zV31FontFamily,
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: z.ink,
            height: 1.25,
          ),
        ),
        const SizedBox(height: ZSpace.sm),
        for (final (icon, key) in [
          (Icons.center_focus_strong_outlined, 'photoTip1'),
          (Icons.wb_sunny_outlined, 'photoTip2'),
          (Icons.image_outlined, 'photoTip3'),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: ZSpace.xs),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: z.primary.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: z.primary, size: 20),
                ),
                const SizedBox(width: ZSpace.sm),
                Expanded(child: Text(s[key], style: t.bodyMedium)),
              ],
            ),
          ),
      ],
    );
  }
}
