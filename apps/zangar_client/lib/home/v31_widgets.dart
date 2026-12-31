import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

export '../account/account_widgets.dart' show AccountTheme;

/// App-local V3.1 pieces of Home, Services, search and catalog that the shared library does not provide: the
/// logo header, a list card with a favourite heart, and a carousel card with a heart.

/// The soft card shadow of `V3/elevation/card`.
List<BoxShadow> v31CardShadow() => [
      BoxShadow(color: ZV31.clientLight.ink.withValues(alpha: 0.05), offset: const Offset(0, 2), blurRadius: 6),
      BoxShadow(color: ZV31.clientLight.ink.withValues(alpha: 0.07), offset: const Offset(0, 10), blurRadius: 28, spreadRadius: -8),
    ];

class V31Card extends StatelessWidget {
  const V31Card({super.key, required this.child, this.onTap, this.inkKey});
  final Widget child;
  final VoidCallback? onTap;
  final Key? inkKey;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final radius = BorderRadius.circular(z.radiusCard);
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: radius, boxShadow: v31CardShadow()),
      child: Material(
        color: z.surface,
        shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: z.divider)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(key: inkKey, onTap: onTap, child: child),
      ),
    );
  }
}

class V31SectionHeader extends StatelessWidget {
  const V31SectionHeader({super.key, required this.title, this.action, this.actionKey, this.onAction});
  final String title;
  final String? action;
  final Key? actionKey;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Row(children: [
        Expanded(child: Semantics(header: true, child: Text(title, style: ZV31Text.section.copyWith(color: z.ink)))),
        if (action != null)
          TextButton(
            key: actionKey,
            style: TextButton.styleFrom(padding: const EdgeInsets.only(left: 12), minimumSize: const Size(48, 48)),
            onPressed: onAction,
            child: Text(action!, style: ZV31Text.label.copyWith(color: z.primary)),
          ),
      ]),
    );
  }
}

/// The heart that saves a service or a master, 48 px target on a white disc.
class V31Heart extends StatelessWidget {
  const V31Heart({super.key, required this.favorite, required this.label, required this.onTap, this.disc = true});
  final bool favorite;
  final String label;
  final VoidCallback? onTap;
  final bool disc;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Semantics(
      checked: favorite,
      button: true,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: IconButton(
        tooltip: label,
        onPressed: onTap,
        constraints: const BoxConstraints.tightFor(width: 48, height: 48),
        padding: EdgeInsets.zero,
        icon: Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: disc ? BoxDecoration(color: z.surface.withValues(alpha: 0.92), shape: BoxShape.circle) : null,
          child: Icon(favorite ? Icons.favorite_rounded : Icons.favorite_border_rounded, size: 20, color: favorite ? z.dangerFg : z.ink),
        ),
      ),
    );
  }
}

/// The picture square of a list card: the photo, else a soft tile with a glyph.
class V31Thumb extends StatelessWidget {
  const V31Thumb({super.key, this.image, this.fallback, this.size = 88, this.round = false});
  final Widget? image;
  final Widget? fallback;
  final double size;
  final bool round;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(round ? size : z.radiusThumb),
      child: SizedBox.square(
        dimension: size,
        child: Stack(fit: StackFit.expand, children: [
          ColoredBox(color: z.surfaceAlt),
          Center(child: fallback ?? Icon(Icons.home_repair_service_outlined, size: size * 0.4, color: z.inkMuted)),
          ?image,
        ]),
      ),
    );
  }
}

/// The list card of the V3.1 results and section frames: picture, title, a muted line, the price.
class V31ItemCard extends StatelessWidget {
  const V31ItemCard({super.key, required this.thumb, required this.title, this.meta, this.price, this.extra, this.trailing, this.badge, this.onTap});
  final Widget thumb;
  final String title;
  final String? meta;
  final Widget? price;
  final Widget? extra;
  final Widget? trailing;
  final Widget? badge;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    // With large text the picture and the description give way, or one card grows taller than the list.
    final large = MediaQuery.textScalerOf(context).scale(10) > 13;
    return V31Card(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
        child: Row(children: [
          if (!large) ...[thumb, const SizedBox(width: 12)],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, spacing: 4, children: [
              ?badge,
              Text(title, style: ZV31Text.subtitle.copyWith(color: z.ink)),
              if (meta != null && !large) Text(meta!, maxLines: 2, overflow: TextOverflow.ellipsis, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
              ?extra,
              ?price,
            ]),
          ),
          ?trailing,
        ]),
      ),
    );
  }
}

/// A round "★ 4,9 (12)" line.
class V31Rating extends StatelessWidget {
  const V31Rating({super.key, required this.value, this.count});
  final String value;
  final String? count;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Wrap(spacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
      Icon(Icons.star_rounded, size: 16, color: z.accent),
      Text(value, style: ZV31Text.captionStrong.copyWith(color: z.ink)),
      if (count != null) Text(count!, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
    ]);
  }
}
