import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_workspaces/zangar_workspaces.dart';

/// Building blocks of Business Design V2. The hero gradients and the card radius have no token in zangar_design yet.
const beautyRadius = 17.0;
const beautyHeroGradient = LinearGradient(colors: [Color(0xFF6E2E60), Color(0xFF9B4E82), Color(0xFFBC749B)], stops: [0, .7, 1]);
const moneyHeroGradient = LinearGradient(colors: [Color(0xFF291962), Color(0xFF5639B2), Color(0xFF7251D1)], stops: [0, .78, 1]);
const beautyAccentLine = Color(0xFFBC6F9C);

/// Title row on the page background, then the domain control (root screens) and the screen's own filters.
class BeautyHeader extends StatelessWidget {
  const BeautyHeader({super.key, this.title, this.titleWidget, this.subtitle, this.pills, this.actions, this.onBack});
  final String? title;
  final Widget? titleWidget;
  final String? subtitle;
  final Widget? pills;
  final List<Widget>? actions;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(ZSpace.md, 12, ZSpace.md, ZSpace.xs),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            if (onBack != null) ...[
              SoftIconButton(
                  key: const Key('biz-back'),
                  icon: Icons.chevron_left,
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  onPressed: onBack!),
              const SizedBox(width: ZSpace.sm),
            ],
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                titleWidget ??
                    Text(title!, style: t.titleLarge?.copyWith(fontSize: 23, fontWeight: FontWeight.w800, color: z.ink)),
                if (subtitle != null) Text(subtitle!, style: t.bodySmall?.copyWith(color: z.muted)),
              ]),
            ),
            ...?actions,
          ]),
          if (onBack == null) const WorkspaceSegments(padding: EdgeInsets.only(top: 12)),
          if (pills != null) Padding(padding: const EdgeInsets.only(top: 12), child: pills),
        ]),
      ),
    );
  }
}

/// The soft square button of the headers.
class SoftIconButton extends StatelessWidget {
  const SoftIconButton({super.key, required this.icon, required this.tooltip, required this.onPressed, this.badge});
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: ZSpace.xs),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        style: IconButton.styleFrom(
          backgroundColor: z.primaryContainer,
          foregroundColor: z.primary,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        icon: badge ?? Icon(icon),
      ),
    );
  }
}

class BeautyCard extends StatelessWidget {
  const BeautyCard({super.key, required this.child, this.padding = const EdgeInsets.all(13)});
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Material(
      color: z.card,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(beautyRadius), side: BorderSide(color: z.outline.withValues(alpha: .6))),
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

/// The gradient card with a decorative ring.
class BeautyHero extends StatelessWidget {
  const BeautyHero({super.key, required this.gradient, required this.children});
  final Gradient gradient;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: DecoratedBox(
          decoration: BoxDecoration(gradient: gradient),
          child: Stack(children: [
            Positioned(
              right: -48,
              bottom: -95,
              child: Container(
                width: 200,
                height: 200,
                decoration: BoxDecoration(
                    shape: BoxShape.circle, border: Border.all(color: Colors.white.withValues(alpha: .07), width: 28)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: DefaultTextStyle.merge(
                style: const TextStyle(color: Colors.white),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
              ),
            ),
          ]),
        ),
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
    return BeautyCard(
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
class BeautyPills extends StatelessWidget {
  const BeautyPills({super.key, required this.labels, required this.selected, required this.onSelected});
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
class BeautySegments extends StatelessWidget {
  const BeautySegments({super.key, required this.labels, required this.selected, required this.onSelected});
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
                  key: Key('segment-$i'),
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
