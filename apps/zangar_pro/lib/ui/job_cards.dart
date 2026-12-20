import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// White reference card (20dp radius) over the page background; theme-aware surface.
/// Outlined inner card of the reference (16dp radius, hairline border) inside the big white card.
class JobSubCard extends StatelessWidget {
  const JobSubCard({super.key, required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: z.outline.withValues(alpha: 0.55)),
      ),
      child: onTap == null
          ? child
          : InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: onTap,
              child: child,
            ),
    );
  }
}

class JobRefCard extends StatelessWidget {
  const JobRefCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(ZSpace.md),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Material(
      color: z.card,
      elevation: 1,
      shadowColor: Colors.black.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(24),
      child: Padding(padding: padding, child: child),
    );
  }
}
