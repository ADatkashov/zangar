import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'tokens.g.dart';
import 'v31_icons.dart';
import 'v31_layout.dart';
import 'v31_theme.dart';

// V3.1 components (design not accepted; frames may still change). Use them under `zangarV31Theme`.

/// One tab of [ZV31NavBar].
class ZV31NavItem {
  const ZV31NavItem(this.glyph, this.label, {this.key});

  /// Set on the tab's touch target.
  final Key? key;
  final ZV31Glyph glyph;
  final String label;
}

/// The bottom tabs. The default is `V3/NavBar/Client`, with a pill behind the active icon; [ZV31NavBar.work] is
/// `V3/NavBar/Business` (also Pro and Control), with a line over the active tab. Docked (e.g. as
/// `Scaffold.bottomNavigationBar`): it takes its own space and never covers content.
class ZV31NavBar extends StatelessWidget {
  const ZV31NavBar({super.key, required this.items, required this.index, required this.onSelected}) : _work = false;

  const ZV31NavBar.work({super.key, required this.items, required this.index, required this.onSelected}) : _work = true;

  final bool _work;

  final List<ZV31NavItem> items;
  final int index;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return DecoratedBox(
      decoration: _work
          ? BoxDecoration(
              color: z.surface,
              border: Border(top: BorderSide(color: z.divider)),
            )
          : BoxDecoration(
              color: z.surface,
              borderRadius: BorderRadius.vertical(top: Radius.circular(z.radiusMedia)),
              boxShadow: ZV31.dockShadow,
            ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(8, _work ? 0 : 10, 8, math.max(20, MediaQuery.viewPaddingOf(context).bottom)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, item) in items.indexed)
              Expanded(
                child: Semantics(
                  selected: i == index,
                  button: true,
                  child: InkResponse(
                    key: item.key,
                    onTap: () => onSelected(i),
                    containedInkWell: true,
                    highlightShape: BoxShape.rectangle,
                    // A shrunk label must not shrink the touch target.
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_work) ...[
                            Container(width: 32, height: 3, color: i == index ? z.primary : null),
                            const SizedBox(height: 6),
                            SizedBox(
                              height: 28,
                              child: ZV31Icon(item.glyph, size: 24, color: i == index ? z.primary : z.inkMuted),
                            ),
                            const SizedBox(height: 6),
                          ] else ...[
                            Container(
                              width: 56,
                              height: 32,
                              alignment: Alignment.center,
                              decoration: ShapeDecoration(
                                color: i == index ? z.primarySoft : null,
                                shape: const StadiumBorder(),
                              ),
                              child: ZV31Icon(item.glyph, size: 24, color: i == index ? z.onPrimarySoft : z.inkMuted),
                            ),
                            const SizedBox(height: 4),
                          ],
                          ZV31WholeWords(
                            child: Text(
                              item.label,
                              textAlign: TextAlign.center,
                              style: ZV31Text.microStrong.copyWith(color: i == index ? z.ink : z.inkMuted),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

enum ZV31IconButtonStyle { plain, tonal, onImage }

/// A 48 px icon-only action (`V3/IconButton`). [label] is its accessible name.
class ZV31IconButton extends StatelessWidget {
  const ZV31IconButton({
    super.key,
    required this.glyph,
    required this.label,
    required this.onPressed,
    this.badge = false,
    this.style = ZV31IconButtonStyle.plain,
  });

  final ZV31Glyph glyph;
  final String label;
  final VoidCallback? onPressed;

  /// Accent dot (unread). State it in [label] too: the dot is not announced.
  final bool badge;

  /// Tonal sits on the page, onImage over a photo.
  final ZV31IconButtonStyle style;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return IconButton(
      style: switch (style) {
        ZV31IconButtonStyle.plain => null,
        ZV31IconButtonStyle.tonal => IconButton.styleFrom(backgroundColor: z.surfaceAlt),
        ZV31IconButtonStyle.onImage => IconButton.styleFrom(backgroundColor: z.surface.withValues(alpha: 0.92)),
      },
      tooltip: label,
      onPressed: onPressed,
      constraints: const BoxConstraints.tightFor(width: 48, height: 48),
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          ZV31Icon(glyph, size: 24, color: z.ink),
          if (badge)
            Positioned(
              top: -3,
              right: -4,
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: z.accent,
                  shape: BoxShape.circle,
                  border: Border.all(color: z.bg, width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// `V3/AppBar`, types Root (tab root: large title, optional domain chip) and Back (pushed screen). Place it first in
/// the screen body; it keeps clear of the status bar itself. The Home type waits for an approved logo.
class ZV31AppBar extends StatelessWidget {
  const ZV31AppBar.root({
    super.key,
    required this.title,
    this.chip,
    this.onChip,
    this.textAction,
    this.onTextAction,
    this.actions = const [],
  }) : onBack = null,
       backLabel = null;

  const ZV31AppBar.back({
    super.key,
    required this.title,
    required String this.backLabel,
    required VoidCallback this.onBack,
    this.textAction,
    this.onTextAction,
    this.actions = const [],
  }) : chip = null,
       onChip = null;

  final String title;
  final String? chip;
  final VoidCallback? onChip;
  final String? textAction;
  final VoidCallback? onTextAction;
  final List<ZV31IconButton> actions;
  final VoidCallback? onBack;
  final String? backLabel;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final trailing = <Widget>[
      if (textAction != null)
        TextButton(
          onPressed: onTextAction,
          child: Text(textAction!, style: ZV31Text.bodyStrong.copyWith(color: z.primary)),
        ),
      ...actions,
    ];
    final back = onBack;
    final Widget row = back != null
        ? Row(
            children: [
              ZV31IconButton(glyph: ZV31Glyph.arrowLeft, label: backLabel!, onPressed: back),
              const SizedBox(width: 4),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    style: ZV31Text.subtitle.copyWith(color: z.ink),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              if (trailing.isEmpty) const SizedBox(width: 48) else ...trailing,
            ],
          )
        : Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(title, style: ZV31Text.headline.copyWith(color: z.ink)),
                    ),
                    if (chip != null) _DomainChip(label: chip!, onTap: onChip),
                  ],
                ),
              ),
              ...trailing,
            ],
          );
    return SafeArea(
      bottom: false,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: back != null
              ? const EdgeInsets.symmetric(horizontal: 8, vertical: 4)
              : const EdgeInsets.fromLTRB(20, 8, 8, 8),
          child: row,
        ),
      ),
    );
  }
}

/// The 32 px domain chip of the root bar, with a 48 px touch target.
class _DomainChip extends StatelessWidget {
  const _DomainChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final pill = Container(
      constraints: const BoxConstraints(minHeight: 32),
      padding: const EdgeInsets.only(left: 12, right: 10),
      decoration: ShapeDecoration(
        color: z.surfaceAlt,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(z.radiusChip)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(label, style: ZV31Text.captionStrong.copyWith(color: z.ink)),
          ),
          if (onTap != null) ...[
            const SizedBox(width: 4),
            ZV31Icon(ZV31Glyph.chevronDown, size: 16, color: z.inkMuted),
          ],
        ],
      ),
    );
    if (onTap == null) return Padding(padding: const EdgeInsets.only(top: 4), child: pill);
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(z.radiusChip),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          child: Align(widthFactor: 1, heightFactor: 1, child: pill),
        ),
      ),
    );
  }
}

/// `V3/ListRow`: settings, addresses, search results, history. Leading is nothing, a [icon] tile, or a widget
/// (40 px avatar, 56 px thumbnail). The chevron shows when the row can be tapped.
class ZV31ListRow extends StatelessWidget {
  const ZV31ListRow({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.leading,
    this.trailing,
    this.onTap,
    this.destructive = false,
    this.showChevron = true,
  }) : assert(icon == null || leading == null);

  final String title;
  final String? subtitle;
  final ZV31Glyph? icon;
  final Widget? leading;
  final String? trailing;
  final VoidCallback? onTap;

  /// Title and icon in the danger colour (sign out, delete).
  final bool destructive;

  /// Set false for a row that acts in place rather than opening a screen.
  final bool showChevron;

  Widget _heading(ZV31 z, Color ink) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(title, style: ZV31Text.subtitle.copyWith(color: ink)),
      if (subtitle != null) ...[
        const SizedBox(height: 2),
        Text(subtitle!, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
      ],
    ],
  );

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final ink = destructive ? z.dangerFg : z.ink;
    final head =
        leading ??
        (icon == null
            ? null
            : Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusThumb)),
                child: ZV31Icon(icon!, size: 20, color: ink),
              ));
    return MergeSemantics(
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 66),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 9),
            child: Row(
              children: [
                if (head != null) ...[head, const SizedBox(width: 12)],
                Expanded(
                  child: trailing == null
                      ? _heading(z, ink)
                      : ZV31EndOrBelow(
                          centerEnd: true,
                          start: _heading(z, ink),
                          end: Text(trailing!, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
                        ),
                ),
                if (onTap != null && showChevron) ...[
                  const SizedBox(width: 12),
                  ZV31Icon(ZV31Glyph.chevronRight, size: 20, color: z.inkMuted),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The card that holds list rows: surface, card radius, a divider between rows unless [dividers] is false.
class ZV31ListGroup extends StatelessWidget {
  const ZV31ListGroup({super.key, required this.children, this.dividers = true});

  final List<Widget> children;
  final bool dividers;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, child) in children.indexed) ...[if (dividers && i > 0) const Divider(), child],
        ],
      ),
    ),
  );
}
