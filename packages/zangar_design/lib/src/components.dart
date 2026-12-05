import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Bordered card (no heavy shadow). Theme aware (light/dark).
class ZCard extends StatelessWidget {
  const ZCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(ZSpace.md),
  });
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final radius = BorderRadius.circular(ZSpace.radius);
    return Material(
      color: z.card,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: z.outline),
      ),
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

enum ZStatusKind { pending, confirmed, success, neutral, declined, danger }

/// Status badge. Colour never carries the status alone: every kind has an icon and a text label (TOKENS.md rule).
class ZStatusBadge extends StatelessWidget {
  const ZStatusBadge({super.key, required this.kind, required this.label});
  final ZStatusKind kind;
  final String label;

  static IconData iconFor(ZStatusKind kind) => switch (kind) {
    ZStatusKind.pending => Icons.schedule,
    ZStatusKind.confirmed => Icons.check_circle_outline,
    ZStatusKind.success => Icons.task_alt,
    ZStatusKind.neutral => Icons.remove_circle_outline,
    ZStatusKind.declined => Icons.block,
    ZStatusKind.danger => Icons.error_outline,
  };

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final c = switch (kind) {
      ZStatusKind.pending || ZStatusKind.declined => z.pending,
      ZStatusKind.confirmed => z.confirmed,
      ZStatusKind.success => z.success,
      ZStatusKind.neutral => z.neutral,
      ZStatusKind.danger => ZStatusColors(fg: z.danger, bg: z.card),
    };
    return Semantics(
      container: true,
      label: label,
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: c.bg,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: c.fg.withValues(alpha: 0.25)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(iconFor(kind), size: 16, color: c.fg),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    color: c.fg,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    height: 1.2,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Skeleton placeholder block (static: no shimmer, so it also satisfies "reduce motion").
class ZSkeleton extends StatelessWidget {
  const ZSkeleton({super.key, this.width, this.height = 16});
  final double? width;
  final double height;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: ZangarColors.of(context).skeleton,
        borderRadius: BorderRadius.circular(8),
      ),
    ),
  );
}
