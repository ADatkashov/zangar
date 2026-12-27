import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// The shell switches to the wide layout at this width; below it the AppBar already
/// carries the section title.
const double kCompactWidth = 900;

bool isCompactWidth(BuildContext context) =>
    MediaQuery.sizeOf(context).width < kCompactWidth;

/// In-page section header: title hidden on compact width (the AppBar shows it), the
/// subtitle wraps to two lines, actions stay on the right.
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
    final compact = isCompactWidth(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        ZSpace.md,
        compact ? ZSpace.sm : ZSpace.md,
        ZSpace.md,
        0,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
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
                Padding(
                  padding: EdgeInsets.only(top: compact ? 8 : 0),
                  child: Text(
                    subtitle,
                    key: const Key('section-subtitle'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: t.bodyMedium?.copyWith(
                      color: ZangarColors.of(context).muted,
                    ),
                  ),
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

/// Horizontally scrollable tab row with a fade + chevron hint while more tabs are off-screen.
class ScrollableTabs extends StatefulWidget {
  const ScrollableTabs({super.key, required this.children});
  final List<Widget> children;

  @override
  State<ScrollableTabs> createState() => _ScrollableTabsState();
}

class _ScrollableTabsState extends State<ScrollableTabs> {
  final _c = ScrollController();
  bool _more = true;

  @override
  void initState() {
    super.initState();
    _c.addListener(_sync);
    WidgetsBinding.instance.addPostFrameCallback((_) => _sync());
  }

  void _sync() {
    if (!_c.hasClients) return;
    final more = _c.position.maxScrollExtent - _c.offset > 4;
    if (more != _more) setState(() => _more = more);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bg = Theme.of(context).scaffoldBackgroundColor;
    return Stack(
      children: [
        SingleChildScrollView(
          controller: _c,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: ZSpace.md),
          child: Row(mainAxisSize: MainAxisSize.min, children: widget.children),
        ),
        if (_more)
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            child: IgnorePointer(
              key: const Key('tabs-more-hint'),
              child: Container(
                width: 36,
                alignment: Alignment.centerRight,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [bg.withValues(alpha: 0), bg],
                  ),
                ),
                child: Icon(
                  Icons.chevron_right,
                  size: 20,
                  color: ZangarColors.of(context).muted,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// KPI tile: fixed-width card in the scrolling strip, flexible card in the compact grid.
Widget zKpiTile(
  BuildContext context,
  String key,
  String label,
  String value,
  IconData icon,
  Color tint, {
  String? note,
}) {
  final t = Theme.of(context).textTheme;
  final z = ZangarColors.of(context);
  final compact = isCompactWidth(context);
  final card = ZCard(
    key: Key(key),
    child: Row(
      children: [
        Container(
          width: compact ? 34 : 42,
          height: compact ? 34 : 42,
          decoration: BoxDecoration(
            color: tint.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: compact ? 18 : 21, color: tint),
        ),
        SizedBox(width: compact ? ZSpace.xs : ZSpace.sm),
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
                style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (note != null)
                Text(
                  note,
                  style: t.bodySmall?.copyWith(color: z.muted),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
            ],
          ),
        ),
      ],
    ),
  );
  return compact
      ? card
      : Padding(
          padding: const EdgeInsets.only(right: ZSpace.md),
          child: SizedBox(width: 230, child: card),
        );
}

/// KPI strip: 2-column wrap on compact width (nothing clipped), horizontal scroll otherwise.
class KpiStrip extends StatelessWidget {
  const KpiStrip({
    super.key,
    required this.children,
    this.padding = EdgeInsets.zero,
  });
  final List<Widget> children;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    if (!isCompactWidth(context)) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: padding,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      );
    }
    return Padding(
      padding: padding,
      child: LayoutBuilder(
        builder: (context, bounds) {
          const gap = ZSpace.sm;
          final w = (bounds.maxWidth - gap) / 2;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [for (final c in children) SizedBox(width: w, child: c)],
          );
        },
      ),
    );
  }
}
