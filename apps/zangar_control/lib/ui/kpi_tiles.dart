import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// KPI tile (disputes list ref 181, Business list). Fills its parent's width; the parent decides the grid.
class KpiTile extends StatelessWidget {
  const KpiTile({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.tint,
  });
  final String label;
  final String value;
  final IconData icon;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return ZCard(
      child: Semantics(
        container: true,
        label: '$label: $value',
        excludeSemantics: true,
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
    );
  }
}

/// KPI row: a single row on wide screens, a 2-column grid on phones so no tile is cut off.
class KpiGrid extends StatelessWidget {
  const KpiGrid({super.key, required this.tiles});
  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) {
    // Large text: a compact scrolling strip keeps the list below visible instead of pushing it off a short screen.
    if (MediaQuery.textScalerOf(context).scale(16) > 22) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final tile in tiles)
              Padding(
                padding: const EdgeInsets.only(right: ZSpace.md),
                child: SizedBox(width: 200, child: tile),
              ),
          ],
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, bounds) {
        final columns = bounds.maxWidth >= 760 ? tiles.length : 2;
        final width = (bounds.maxWidth - ZSpace.md * (columns - 1)) / columns;
        return Wrap(
          spacing: ZSpace.md,
          runSpacing: ZSpace.md,
          children: [
            for (final tile in tiles) SizedBox(width: width, child: tile),
          ],
        );
      },
    );
  }
}
