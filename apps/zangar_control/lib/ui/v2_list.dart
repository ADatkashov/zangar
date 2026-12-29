import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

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
  const V2Row({super.key, required this.leading, required this.title, this.subtitle, this.trailing, this.onTap});
  final Widget leading;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.sm),
      child: ZCard(
        onTap: onTap,
        child: Row(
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
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: ZSpace.sm), trailing!],
          ],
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
