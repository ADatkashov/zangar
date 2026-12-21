import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// White reference card (20dp radius) over the page background; theme-aware surface.
class EmployeeCard extends StatelessWidget {
  const EmployeeCard({super.key, required this.child});

  final Widget child;
  static const _padding = EdgeInsets.all(ZSpace.md);

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Material(
      color: z.card,
      elevation: 1,
      shadowColor: Colors.black.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(20),
      child: Padding(padding: _padding, child: child),
    );
  }
}
