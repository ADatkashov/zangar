import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// KPI tile of the clients list header (extracted from `ClientsScreen`).
Widget clientKpiTile(
  BuildContext context,
  double width,
  String key,
  String label,
  String value,
  IconData icon,
  Color tint,
) {
  final t = Theme.of(context).textTheme;
  final z = ZangarColors.of(context);
  return Padding(
    padding: const EdgeInsets.only(right: ZSpace.md),
    child: SizedBox(
      width: width,
      child: ZCard(
        key: Key(key),
        padding: EdgeInsets.symmetric(
          horizontal: 16,
          vertical: width > 290 ? 28 : 16,
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: tint.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 21, color: tint),
            ),
            const SizedBox(width: ZSpace.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: t.bodySmall?.copyWith(color: z.muted),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    value,
                    style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
