import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// One pastel KPI tile of the business home.
class OverviewKpiTile extends StatelessWidget {
  const OverviewKpiTile({super.key, required this.icon, required this.iconColor, required this.bg, required this.value, required this.label});
  final IconData icon;
  final Color iconColor;
  final Color bg;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Container(
      padding: const EdgeInsets.all(ZSpace.sm),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: iconColor, size: 22),
          const SizedBox(height: ZSpace.xs),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, maxLines: 1, softWrap: false, style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800, fontSize: value.length > 7 ? 16 : null)),
          ),
          FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(label, maxLines: 1, softWrap: false, style: t.bodySmall?.copyWith(color: z.muted))),
        ],
      ),
    );
  }
}
