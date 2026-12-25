part of 'profile_screen.dart';

/// White reference card (20dp radius) over the page background; theme-aware surface.
class _RefCard extends StatelessWidget {
  const _RefCard({super.key, required this.child, this.padding = const EdgeInsets.all(ZSpace.md)});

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
