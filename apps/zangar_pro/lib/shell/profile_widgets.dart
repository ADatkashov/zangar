import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import '../ui/pro_palette.dart';

/// Rounded card that stacks menu rows with hairline dividers.
class ProfileMenuCard extends StatelessWidget {
  const ProfileMenuCard({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Material(
      color: z.card,
      elevation: 1,
      shadowColor: Colors.black.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                indent: 54,
                endIndent: 14,
                color: z.outline.withValues(alpha: 0.6),
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// One tappable profile row: icon, label, optional subtitle, value or pill.
class ProfileMenuRow extends StatelessWidget {
  const ProfileMenuRow({
    super.key,
    required this.icon,
    required this.label,
    this.subtitle,
    this.value,
    this.pill,
    this.onTap,
    this.verticalPadding = 6,
  });
  final double verticalPadding;
  final IconData icon;
  final String label;
  final String? subtitle;
  final String? value;
  final Widget? pill;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Semantics(
      button: onTap != null,
      child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: 14,
          vertical: verticalPadding,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 28),
          child: Row(
            children: [
              Icon(icon, color: ProPalette.emerald, size: 22),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: z.ink,
                        height: 1.25,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: z.muted,
                          height: 1.2,
                        ),
                      ),
                  ],
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 190),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (pill != null)
                      Flexible(fit: FlexFit.loose, child: pill!),
                    if (pill != null && value != null)
                      const SizedBox(width: ZSpace.xs),
                    if (value != null)
                      Flexible(
                        fit: FlexFit.loose,
                        child: Text(
                          value!,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 13, color: z.muted),
                        ),
                      ),
                    if (onTap != null)
                      Icon(
                        Icons.chevron_right,
                        color: z.ink.withValues(alpha: 0.6),
                        size: 22,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
    );
  }
}

/// Lowercases the first letter so a capitalized label reads smoothly after a number («124 выполненных заказов»).
String profileLowerFirst(String value) =>
    value.isEmpty ? value : value[0].toLowerCase() + value.substring(1);

/// White reference card (20dp radius) over the page background; theme-aware surface.
class ProfileRefCard extends StatelessWidget {
  const ProfileRefCard({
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
      borderRadius: BorderRadius.circular(20),
      child: Padding(padding: padding, child: child),
    );
  }
}
