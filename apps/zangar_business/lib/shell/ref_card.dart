import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';

/// Rounded card of the profile reference.
class RefCard extends StatelessWidget {
  const RefCard({super.key, required this.child, this.padding = const EdgeInsets.all(ZSpace.md)});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Material(
      color: z.card,
      elevation: 1,
      shadowColor: Colors.black.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(20),
      child: Padding(padding: padding, child: child),
    );
  }
}

/// Which external navigator opens order addresses.
class NavigatorCard extends StatelessWidget {
  const NavigatorCard({super.key, required this.accent});
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return RefCard(
      padding: EdgeInsets.zero,
      child: ListTileTheme.merge(
        iconColor: accent,
        titleTextStyle: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
        subtitleTextStyle: t.bodySmall?.copyWith(color: ZangarColors.of(context).muted),
        child: const NavigatorPreferenceTile(contentPadding: EdgeInsets.symmetric(horizontal: ZSpace.md)),
      ),
    );
  }
}
