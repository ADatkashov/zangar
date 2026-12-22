import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// Same breakpoint as the shell's wide layout (`control_shell.dart`): below it
/// the AppBar already carries the section title.
bool isCompactShell(BuildContext context) =>
    MediaQuery.sizeOf(context).width < 960 ||
    MediaQuery.textScalerOf(context).scale(16) > 20;

/// In-page header of a section screen. On compact widths the section title is
/// omitted (the AppBar shows it) and the subtitle wraps to two lines instead of
/// being cut with an ellipsis.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.actions = const [],
  });

  final String title;
  final String subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final compact = isCompactShell(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, 0),
      child: Row(
        crossAxisAlignment: compact
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!compact)
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                  ),
                Text(
                  subtitle,
                  key: const Key('section-subtitle'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: t.bodyMedium?.copyWith(color: z.muted),
                ),
              ],
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}

/// KPI tile used by the Geography and Marketing summaries.
class SectionKpi extends StatelessWidget {
  const SectionKpi({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.tint,
    required this.width,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color tint;
  final double width;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: ZSpace.md),
      child: SizedBox(
        width: width,
        child: ZCard(
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 21, color: tint),
              ),
              const SizedBox(width: ZSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: t.bodySmall?.copyWith(color: z.muted),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      value,
                      style: t.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Horizontally scrollable KPI row; on compact widths two tiles fill the view.
class SectionKpiStrip extends StatelessWidget {
  const SectionKpiStrip({super.key, required this.children});

  /// Builds each tile for the computed width.
  final List<SectionKpi Function(double width)> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, bounds) {
        final width = isCompactShell(context)
            ? (bounds.maxWidth - 3 * ZSpace.md) / 2
            : 220.0;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(
            ZSpace.md,
            ZSpace.sm,
            ZSpace.md,
            0,
          ),
          child: Row(children: [for (final c in children) c(width)]),
        );
      },
    );
  }
}
