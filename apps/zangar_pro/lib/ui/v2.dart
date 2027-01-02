import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';


const _radius = 17.0;

/// Bordered V2 card with an optional tap.
class V2Card extends StatelessWidget {
  const V2Card({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(13)});
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Material(
      color: z.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(_radius),
        side: BorderSide(color: z.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// The soft rounded square with a glyph.
class V2IconTile extends StatelessWidget {
  const V2IconTile(this.icon, {super.key, this.size = 42});
  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: z.primaryContainer, borderRadius: BorderRadius.circular(14)),
      child: Icon(icon, size: size * .52, color: z.primary),
    );
  }
}

/// Icon button of the V2 header (back, bell).
class V2IconButton extends StatelessWidget {
  const V2IconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.dot = false,
  });
  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Stack(
      children: [
        IconButton(
          tooltip: label,
          onPressed: onPressed,
          style: IconButton.styleFrom(
            backgroundColor: z.primaryContainer,
            foregroundColor: z.primary,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          icon: Icon(icon, size: 22),
        ),
        if (dot)
          Positioned(
            key: const Key('header-unread'),
            top: 8,
            right: 8,
            child: DecoratedBox(
              decoration: BoxDecoration(color: z.danger, shape: BoxShape.circle),
              child: const SizedBox(width: 8, height: 8),
            ),
          ),
      ],
    );
  }
}

/// Header of pushed screens: back button, title, optional trailing.
class V2BackHeader extends StatelessWidget {
  const V2BackHeader(this.title, {super.key, this.trailing, this.backKey = const Key('pro-back')});
  final String title;
  final Key backKey;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => SafeArea(
    bottom: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Row(
        children: [
          V2IconButton(
            key: backKey,
            icon: Icons.chevron_left,
            label: MaterialLocalizations.of(context).backButtonTooltip,
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: 10),
          Expanded(child: V2Heading(title, size: 22)),
          ?trailing,
        ],
      ),
    ),
  );
}

class V2Heading extends StatelessWidget {
  const V2Heading(this.text, {super.key, this.size = 17});
  final String text;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    header: true,
    child: Text(
      text,
      style: TextStyle(fontSize: size, fontWeight: FontWeight.w800, color: ZangarColors.of(context).ink),
    ),
  );
}

/// «Сегодня» — section title with an optional «Все ›» link.
class V2Section extends StatelessWidget {
  const V2Section(this.title, {super.key, this.link, this.onLink, this.linkKey});
  final String title;
  final String? link;
  final VoidCallback? onLink;
  final Key? linkKey;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 10),
    child: Row(
      children: [
        Expanded(child: V2Heading(title)),
        if (link != null) TextButton(key: linkKey, onPressed: onLink, child: Text('$link ›')),
      ],
    ),
  );
}

class V2Chip extends StatelessWidget {
  const V2Chip(this.label, this.colors, {super.key});
  final String label;
  final ZStatusColors colors;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(color: colors.bg, borderRadius: BorderRadius.circular(8)),
    child: Text(
      label,
      style: TextStyle(color: colors.fg, fontSize: 11, fontWeight: FontWeight.w700),
    ),
  );
}

/// The gradient block with two soft rings' worth of depth: availability, income and rating.
class V2Hero extends StatelessWidget {
  const V2Hero({super.key, required this.colors, required this.child});
  final List<Color> colors;
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(20),
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.centerLeft, end: Alignment.bottomRight, colors: colors),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -48,
            bottom: -95,
            child: Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(width: 28, color: Colors.white.withValues(alpha: .07)),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: DefaultTextStyle.merge(
              style: const TextStyle(color: Colors.white),
              child: child,
            ),
          ),
        ],
      ),
    ),
  );
}

/// Label with glyph, big number, hint.
class V2Metric extends StatelessWidget {
  const V2Metric({super.key, required this.label, required this.value, required this.hint, required this.icon});
  final String label;
  final String value;
  final String hint;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final small = TextStyle(fontSize: 11, color: z.muted);
    return V2Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: small)),
              Icon(icon, size: 17, color: z.primary),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: z.ink),
            ),
          ),
          Text(hint, style: small),
        ],
      ),
    );
  }
}

/// Two metrics per row.
class V2MetricGrid extends StatelessWidget {
  const V2MetricGrid(this.metrics, {super.key});
  final List<V2Metric> metrics;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < metrics.length; i += 2)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: metrics[i]),
                const SizedBox(width: 10),
                Expanded(child: i + 1 < metrics.length ? metrics[i + 1] : const SizedBox()),
              ],
            ),
          ),
        ),
    ],
  );
}

/// Icon tile, title, muted line and a chevron when it opens something.
class V2Item extends StatelessWidget {
  const V2Item({super.key, required this.title, this.subtitle, this.icon, this.trailing, this.onTap});
  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: V2Card(
        onTap: onTap,
        child: Row(
          children: [
            if (icon != null) ...[V2IconTile(icon!), const SizedBox(width: 10)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: z.ink),
                  ),
                  if (subtitle != null) Text(subtitle!, style: TextStyle(fontSize: 12, color: z.muted)),
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: ZSpace.sm),
              trailing!,
            ] else if (onTap != null)
              Icon(Icons.chevron_right, color: z.muted),
          ],
        ),
      ),
    );
  }
}

class V2Note extends StatelessWidget {
  const V2Note(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: z.primaryContainer, borderRadius: BorderRadius.circular(12)),
      child: Text(text, style: TextStyle(color: z.muted, fontSize: 12, height: 1.45)),
    );
  }
}

class V2Empty extends StatelessWidget {
  const V2Empty(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => V2Card(
    padding: const EdgeInsets.all(20),
    child: Center(
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(color: ZangarColors.of(context).muted),
      ),
    ),
  );
}

/// Full-width V2 button: solid, or [soft] (tinted), optionally in the danger colour.
class V2Button extends StatelessWidget {
  const V2Button({super.key, required this.label, required this.onPressed, this.soft = false, this.danger = false});
  final String label;
  final VoidCallback? onPressed;
  final bool soft;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final tone = danger ? z.danger : z.primary;
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          minimumSize: const Size(ZSpace.minTarget, ZSpace.minTarget),
          backgroundColor: soft ? tone.withValues(alpha: .1) : tone,
          foregroundColor: soft ? tone : (danger ? z.onDanger : z.onPrimary),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

/// Initials circle of a person the server named.
class V2Avatar extends StatelessWidget {
  const V2Avatar(this.name, {super.key, this.size = 44});
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: z.primaryContainer,
      child: Text(
        name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).take(2).map((w) => w.characters.first.toUpperCase()).join(),
        textScaler: TextScaler.noScaling,
        style: TextStyle(color: z.primary, fontWeight: FontWeight.w800, fontSize: size * .3),
      ),
    );
  }
}
