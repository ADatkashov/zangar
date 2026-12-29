import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// Shared building blocks of Business Design V2, used by both domains. The card radius has no token yet.
const bizRadius = 17.0;

class BizCard extends StatelessWidget {
  const BizCard({super.key, required this.child, this.padding = const EdgeInsets.all(13)});
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Material(
      color: z.card,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(bizRadius), side: BorderSide(color: z.outline.withValues(alpha: .6))),
      child: Padding(padding: padding, child: child),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.link, this.onLink});
  final String title;
  final String? link;
  final VoidCallback? onLink;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: ZSpace.sm),
        child: Row(children: [
          Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
          if (link != null) TextButton(onPressed: onLink, child: Text('$link ›')),
        ]),
      );
}

/// Label and icon, a large value and a short explanation.
class Metric extends StatelessWidget {
  const Metric({super.key, required this.label, required this.value, this.note, this.icon, this.onTap});
  final String label;
  final String value;
  final String? note;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return BizCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(label, style: t.bodySmall?.copyWith(color: z.muted))),
              if (icon != null) Icon(icon, size: 17, color: z.primary),
            ]),
            const SizedBox(height: 6),
            Text(value, style: t.titleLarge?.copyWith(fontSize: 23, fontWeight: FontWeight.w800)),
            if (note != null) Text(note!, style: t.bodySmall?.copyWith(color: z.muted)),
          ]),
        ),
      ),
    );
  }
}

/// Equal-height cards side by side.
class MetricRow extends StatelessWidget {
  const MetricRow(this.tiles, {super.key});
  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, tile) in tiles.indexed) ...[if (i > 0) const SizedBox(width: 10), Expanded(child: tile)],
        ]),
      );
}

/// Filter chips: the chosen one is filled.
class BizPills extends StatelessWidget {
  const BizPills({super.key, required this.labels, required this.selected, required this.onSelected});
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (final (i, label) in labels.indexed)
          Padding(
            padding: const EdgeInsets.only(right: ZSpace.sm),
            child: ChoiceChip(
              key: Key('pill-$i'),
              label: Text(label),
              showCheckmark: false,
              selected: i == selected,
              selectedColor: z.primary,
              backgroundColor: z.card,
              labelStyle: TextStyle(fontWeight: FontWeight.w600, color: i == selected ? z.onPrimary : z.ink),
              shape: StadiumBorder(side: BorderSide(color: z.outline)),
              onSelected: (_) => onSelected(i),
            ),
          ),
      ]),
    );
  }
}

/// Equal segments in a soft bar (periods).
class BizSegments extends StatelessWidget {
  const BizSegments({super.key, required this.labels, required this.selected, required this.onSelected, this.keys});

  /// Keys of the segments when a screen already names them; `segment-$i` otherwise.
  final List<Key>? keys;
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Container(
      padding: const EdgeInsets.all(ZSpace.xs),
      decoration: BoxDecoration(color: z.primaryContainer, borderRadius: BorderRadius.circular(ZSpace.radiusLarge)),
      child: Row(children: [
        for (final (i, label) in labels.indexed)
          Expanded(
            child: Semantics(
              selected: i == selected,
              button: true,
              child: Material(
                color: i == selected ? z.card : Colors.transparent,
                borderRadius: BorderRadius.circular(ZSpace.radius),
                child: InkWell(
                  key: keys?[i] ?? Key('segment-$i'),
                  borderRadius: BorderRadius.circular(ZSpace.radius),
                  onTap: () => onSelected(i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 2),
                    child: Text(label,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w700, color: i == selected ? z.primary : z.muted)),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

class BizChip extends StatelessWidget {
  const BizChip(this.label, this.colors, {super.key});
  final String label;
  final ZStatusColors colors;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(color: colors.bg, borderRadius: BorderRadius.circular(99)),
        child: Text(label, style: TextStyle(color: colors.fg, fontSize: 12, fontWeight: FontWeight.w600)),
      );
}

/// Rows as separate cards, as in the V2 lists.
class BizRows extends StatelessWidget {
  const BizRows({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, child) in children.indexed)
          Padding(padding: EdgeInsets.only(top: i == 0 ? 0 : ZSpace.sm), child: BizCard(padding: EdgeInsets.zero, child: child)),
      ]);
}

/// Icon tile, title, subtitle and a trailing widget (a chevron when it opens something).
class BizRow extends StatelessWidget {
  const BizRow(
      {super.key, required this.title, this.subtitle, this.icon, this.initial, this.imageUrl, this.trailing, this.onTap});
  final String? imageUrl;
  final String title;
  final String? subtitle;
  final IconData? icon;
  final String? initial;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(bizRadius),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
        child: Row(children: [
          if (icon != null || initial != null) ...[
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              clipBehavior: Clip.antiAlias,
              // People are round, things are rounded squares.
              decoration: BoxDecoration(color: scheme.primaryContainer, borderRadius: BorderRadius.circular(initial == null ? 14 : 20)),
              child: BizAvatar(imageUrl: imageUrl, icon: icon, initial: initial),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              if (subtitle != null) Text(subtitle!, style: t.bodySmall?.copyWith(color: z.muted)),
            ]),
          ),
          if (trailing != null) ...[const SizedBox(width: ZSpace.sm), trailing!] else if (onTap != null) Icon(Icons.chevron_right, color: z.muted),
        ]),
      ),
    );
  }
}

/// The picture when there is one (and it loads), otherwise the icon or the initial.
class BizAvatar extends StatelessWidget {
  const BizAvatar({super.key, this.imageUrl, this.icon, this.initial});
  final String? imageUrl;
  final IconData? icon;
  final String? initial;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    final fallback = Center(
      child: icon != null
          ? Icon(icon, color: color, size: 22)
          : Text(initial ?? '?', style: TextStyle(color: color, fontWeight: FontWeight.w800)),
    );
    final url = imageUrl;
    if (url == null) return fallback;
    return Image.network(url, fit: BoxFit.cover, width: double.infinity, height: double.infinity, errorBuilder: (_, _, _) => fallback);
  }
}

class BizNote extends StatelessWidget {
  const BizNote(this.text, {super.key, this.icon = Icons.info_outline, this.warning = false});
  final String text;
  final IconData icon;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final fg = warning ? z.pending.fg : z.onPrimaryContainer;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: warning ? z.pending.bg : z.primaryContainer, borderRadius: BorderRadius.circular(16)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: fg, size: 20),
        const SizedBox(width: ZSpace.sm),
        Expanded(child: Text(text, style: TextStyle(color: fg))),
      ]),
    );
  }
}
