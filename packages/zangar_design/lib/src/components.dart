import 'package:material_ui/material_ui.dart';

import 'adaptive.dart';
import 'tokens.dart';
import 'v31_cards.dart';
import 'v31_icons.dart';
import 'v31_theme.dart';

/// Bordered card (no heavy shadow). Theme aware (light/dark).
class ZCard extends StatelessWidget {
  const ZCard({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(ZSpace.md)});
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    // V3.1 cards are rounder: 22 in Client, 12 in the work apps.
    final radius = BorderRadius.circular(Theme.of(context).extension<ZV31>()?.radiusCard ?? ZSpace.radius);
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
/// Under `zangarV31Theme` it is drawn as `V3/StatusTag` ([ZV31StatusTag]).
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

  Widget _v31() {
    final (tone, glyph) = switch (kind) {
      ZStatusKind.pending => (ZV31Tone.warning, null),
      ZStatusKind.confirmed => (ZV31Tone.info, null),
      ZStatusKind.success => (ZV31Tone.success, null),
      ZStatusKind.neutral => (ZV31Tone.neutral, ZV31Glyph.removeCircle),
      ZStatusKind.declined => (ZV31Tone.warning, ZV31Glyph.block),
      ZStatusKind.danger => (ZV31Tone.danger, null),
    };
    return Semantics(
      container: true,
      label: label,
      child: ExcludeSemantics(
        child: ZV31StatusTag(label, tone: tone, glyph: glyph),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (Theme.of(context).extension<ZV31>() != null) return _v31();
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
                  style: TextStyle(color: c.fg, fontSize: 13, fontWeight: FontWeight.w600, height: 1.2),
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
      decoration: BoxDecoration(color: ZangarColors.of(context).skeleton, borderRadius: BorderRadius.circular(8)),
    ),
  );
}

/// PRELIMINARY (no accepted design yet, not used by products): a slow pulse over skeletons while content loads.
/// Still when the user asked for less motion.
class ZShimmer extends StatefulWidget {
  const ZShimmer({super.key, required this.child});
  final Widget child;
  @override
  State<ZShimmer> createState() => _ZShimmerState();
}

class _ZShimmerState extends State<ZShimmer> with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(vsync: this, duration: ZMotion.sheet * 3, value: 1);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ZReducedMotion.of(context)) {
      _pulse
        ..stop()
        ..value = 1;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      FadeTransition(opacity: Tween(begin: 0.45, end: 1.0).animate(_pulse), child: widget.child);
}
