import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// Dashboard blocks of Control Design V2, shared by the directions.

/// The "ZANGAR Control" wordmark of the V2 header and sidebar.
class ControlWordmark extends StatelessWidget {
  const ControlWordmark({super.key, this.color, this.accent, this.style});
  final Color? color;
  final Color? accent;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final base = style ?? Theme.of(context).textTheme.titleLarge;
    return Text.rich(
      TextSpan(children: [
        TextSpan(text: 'ZANGAR ', style: TextStyle(color: color ?? z.ink, letterSpacing: 1.2, fontWeight: FontWeight.w900)),
        TextSpan(text: 'Control', style: TextStyle(color: accent ?? z.primary, fontWeight: FontWeight.w700)),
      ]),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: base,
    );
  }
}

/// The direction card at the top of a dashboard: gradient, name, the count of visits or orders in progress and the
/// way to their registry.
class DirectionHero extends StatelessWidget {
  const DirectionHero({
    super.key,
    required this.note,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.colors,
    this.count,
    this.actionKey,
    this.actionLabel,
    this.onAction,
  });
  final String note;
  final String title;
  final String subtitle;
  final IconData icon;
  final List<Color> colors;

  /// "3 активных"; absent while unknown.
  final String? count;
  final Key? actionKey;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final soft = t.bodySmall?.copyWith(color: Colors.white70);
    return Container(
      padding: const EdgeInsets.all(ZSpace.md),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(ZSpace.radiusLarge),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(child: Text(note, style: soft)),
              Icon(icon, color: Colors.white),
            ],
          ),
          const SizedBox(height: ZSpace.sm),
          Text(title, style: t.headlineSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
          Text(subtitle, style: soft),
          const SizedBox(height: ZSpace.md),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: ZSpace.md,
              runSpacing: ZSpace.sm,
              children: [
                Text(count ?? '', style: t.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
                if (onAction != null)
                  FilledButton(
                    key: actionKey,
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: colors.first,
                      minimumSize: const Size(64, 44),
                    ),
                    onPressed: onAction,
                    child: Text('$actionLabel →'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

typedef QuickAction = ({String id, String label, IconData icon, VoidCallback onTap});

/// Soft tiles, three or two in a row.
class QuickActions extends StatelessWidget {
  const QuickActions({super.key, required this.title, required this.keyPrefix, required this.actions});
  final String title;
  final String keyPrefix;
  final List<QuickAction> actions;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: ZSpace.sm),
        LayoutBuilder(
          builder: (context, bounds) {
            final columns = bounds.maxWidth >= 640 ? 6 : (bounds.maxWidth >= 360 ? 3 : 2);
            final width = (bounds.maxWidth - ZSpace.sm * (columns - 1)) / columns;
            return Wrap(
              spacing: ZSpace.sm,
              runSpacing: ZSpace.sm,
              children: [
                for (final a in actions)
                  SizedBox(
                    width: width,
                    child: InkWell(
                      key: Key('$keyPrefix${a.id}'),
                      borderRadius: BorderRadius.circular(ZSpace.radiusLarge),
                      onTap: a.onTap,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: ZSpace.xs, vertical: ZSpace.md),
                        decoration: BoxDecoration(
                          color: z.primaryContainer,
                          borderRadius: BorderRadius.circular(ZSpace.radiusLarge),
                        ),
                        child: Column(
                          children: [
                            Icon(a.icon, color: z.onPrimaryContainer),
                            const SizedBox(height: ZSpace.xs),
                            Text(a.label,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700)),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
