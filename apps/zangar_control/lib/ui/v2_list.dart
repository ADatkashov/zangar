import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'strings.dart';

/// List rows and review cards of Control Design V2.

/// Soft rounded square behind a row icon.
class IconTile extends StatelessWidget {
  const IconTile({super.key, required this.icon, this.tint});
  final IconData icon;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(color: z.primaryContainer, borderRadius: BorderRadius.circular(14)),
      child: Icon(icon, size: 22, color: tint ?? z.onPrimaryContainer),
    );
  }
}

/// A bordered list card: leading tile or avatar, bold title, muted line and a trailing mark.
class V2Row extends StatelessWidget {
  const V2Row({super.key, required this.leading, required this.title, this.subtitle, this.trailing, this.onTap, this.footer = const []});
  final Widget leading;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// Further lines under the subtitle, such as a deadline.
  final List<Widget> footer;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final largeText = MediaQuery.textScalerOf(context).scale(16) > 20;
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.sm),
      child: ZCard(
        onTap: onTap,
        child: LayoutBuilder(
          builder: (context, bounds) {
            // A narrow phone or large text puts the pill under the texts instead of squeezing them.
            final under = trailing != null && (largeText || bounds.maxWidth < 300);
            return Row(
              children: [
                leading,
                const SizedBox(width: ZSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: t.titleSmall?.copyWith(fontWeight: FontWeight.w800), maxLines: 2, overflow: TextOverflow.ellipsis),
                      if (subtitle != null)
                        Text(subtitle!, style: t.bodySmall?.copyWith(color: z.muted), maxLines: 2, overflow: TextOverflow.ellipsis),
                      ...footer,
                      if (under) FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: trailing),
                    ],
                  ),
                ),
                if (trailing != null && !under) ...[const SizedBox(width: ZSpace.sm), trailing!],
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The chevron of a row that opens something.
class RowChevron extends StatelessWidget {
  const RowChevron({super.key});

  @override
  Widget build(BuildContext context) => Icon(Icons.chevron_right, color: ZangarColors.of(context).muted);
}

/// A card waiting for a decision: title, status pill, note and large buttons side by side.
class DecisionCard extends StatelessWidget {
  const DecisionCard({super.key, required this.title, required this.pill, required this.note, required this.actions, this.details});
  final String title;
  final Widget pill;
  final String note;

  /// One or two buttons; each takes an equal share of the width.
  final List<Widget> actions;
  final List<Widget>? details;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.sm),
      child: ZCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: Text(title, style: t.titleSmall?.copyWith(fontWeight: FontWeight.w800))),
                const SizedBox(width: ZSpace.sm),
                pill,
              ],
            ),
            const SizedBox(height: ZSpace.sm),
            Text(note, style: t.bodySmall?.copyWith(color: z.muted)),
            ...?details,
            if (actions.isNotEmpty) ...[
              const SizedBox(height: ZSpace.sm),
              Row(
                children: [
                  for (var i = 0; i < actions.length; i++) ...[
                    if (i > 0) const SizedBox(width: ZSpace.sm),
                    Expanded(child: actions[i]),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The soft full-width button above a list ("mark as read").
class SoftButton extends StatelessWidget {
  const SoftButton({super.key, required this.label, required this.onPressed});
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        style: FilledButton.styleFrom(backgroundColor: z.primaryContainer, foregroundColor: z.onPrimaryContainer),
        onPressed: onPressed,
        child: Text(label),
      ),
    );
  }
}

/// Search of a V2 list with the button that opens counters and filters, and the list's own actions.
class V2SearchRow extends StatelessWidget {
  const V2SearchRow({
    super.key,
    required this.search,
    this.toggleKey,
    this.open = false,
    this.onToggle,
    this.filtered = false,
    this.trailing = const [],
  });

  final Widget search;
  final Key? toggleKey;
  final bool open;

  /// Null hides the button.
  final VoidCallback? onToggle;

  /// A filter is set: the button says so even while the panel is closed.
  final bool filtered;
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.xs, ZSpace.md, ZSpace.xs),
    child: Row(
      children: [
        Expanded(child: search),
        if (onToggle != null)
          IconButton(
            key: toggleKey,
            tooltip: Strings.of(context)['ordFilters'],
            isSelected: open,
            onPressed: onToggle,
            icon: Badge(isLabelVisible: filtered, child: const Icon(Icons.tune)),
          ),
        ...trailing,
      ],
    ),
  );
}

/// The opened panel of counters and filters; it scrolls instead of pushing the list off a short screen.
class V2MorePanel extends StatelessWidget {
  const V2MorePanel({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.4),
    child: SingleChildScrollView(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    ),
  );
}

/// The gradient figure that heads a V2 money or rating screen: caption, one large value and a note under it.
class V2Hero extends StatelessWidget {
  const V2Hero({super.key, required this.label, required this.value, this.note, this.child});
  final String label;
  final String value;
  final String? note;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final z = ZangarColors.of(context);
    final on = scheme.onPrimary;
    return Semantics(
      container: true,
      child: Container(
        padding: const EdgeInsets.all(ZSpace.md),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [z.primary, Color.lerp(z.primary, scheme.surfaceTint, 0.45)!]),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: t.bodySmall?.copyWith(color: on.withValues(alpha: 0.85))),
            Text(value, style: t.headlineMedium?.copyWith(color: on, fontWeight: FontWeight.w800)),
            ?child,
            if (note != null) Text(note!, style: t.bodySmall?.copyWith(color: on.withValues(alpha: 0.85))),
          ],
        ),
      ),
    );
  }
}
