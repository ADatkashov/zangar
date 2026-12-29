import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// Brand mark and product name at the top of the Control sidebar; only the mark when the sidebar is collapsed.
class SidebarBrand extends StatelessWidget {
  const SidebarBrand({super.key, required this.collapsed});

  final bool collapsed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      collapsed ? 14 : 18,
      18,
      collapsed ? 14 : 18,
      20,
    ),
    child: Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(11),
          ),
          child: CustomPaint(
            painter: ZangarMarkPainter(Colors.white),
            size: const Size(38, 38),
          ),
        ),
        if (!collapsed) ...[
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ZANGAR',
                  maxLines: 1,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                  ),
                ),
                Text(
                  'Control',
                  maxLines: 1,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: Colors.white70),
                ),
              ],
            ),
          ),
        ],
      ],
    ),
  );
}
