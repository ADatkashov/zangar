import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_workspaces/zangar_workspaces.dart';

import 'biz_colors.dart';

/// Four-petal clover mark of ZANGAR Business; the top-right petal is a tint.
class BizCloverMark extends StatelessWidget {
  const BizCloverMark({super.key, this.size = 28, this.opacity = 1});
  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size * .95,
    child: CustomPaint(painter: BizCloverPainter(opacity: opacity)),
  );
}

class BizCloverPainter extends CustomPainter {
  const BizCloverPainter({this.opacity = 1});
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    final g = size.width * 0.04;
    final cw = (size.width - g) / 2, ch = (size.height - g) / 2;
    const big = Radius.circular(1000);
    final r = Radius.circular(cw * 0.12);
    RRect petal(double x, double y, bool l, bool t) => RRect.fromRectAndCorners(
      Rect.fromLTWH(x, y, cw, ch),
      topLeft: (!l && !t) ? r : big,
      topRight: (l && !t) ? r : big,
      bottomLeft: (!l && t) ? r : big,
      bottomRight: (l && t) ? r : big,
    );
    final white = Paint()
      ..color = const Color(0xFFFBF9FE).withValues(alpha: opacity);
    canvas.drawRRect(petal(0, 0, true, true), white);
    canvas.drawRRect(
      petal(cw + g, 0, false, true),
      Paint()..color = const Color(0xFFDACDFB).withValues(alpha: opacity),
    );
    canvas.drawRRect(petal(0, ch + g, true, false), white);
    canvas.drawRRect(petal(cw + g, ch + g, false, false), white);
  }

  @override
  bool shouldRepaint(BizCloverPainter old) => old.opacity != opacity;
}

/// Compact brand lockup: clover + ZANGAR + BUSINESS pill.
class BizBrand extends StatelessWidget {
  const BizBrand({super.key, this.scale = 1});

  /// 1 = header size; larger on the home hero.
  final double scale;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'ZANGAR Business',
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        BizCloverMark(size: 30 * scale),
        SizedBox(width: 8 * scale),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'ZANGAR',
              style: TextStyle(
                color: Colors.white,
                fontSize: 15 * scale,
                fontWeight: FontWeight.w800,
                letterSpacing: 1,
                height: 1.1,
              ),
            ),
            const SizedBox(height: 2),
            DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .18),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 8 * scale, vertical: 1),
                child: Text(
                  'BUSINESS',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 8.5 * scale,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 2,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

/// Design V2 page header shared by every Business screen: soft square back button, bold title,
/// soft action buttons, the domain control on root screens of a two-domain owner and an optional
/// bottom slot (search field, stepper, filter chips).
class BizHeader extends StatelessWidget {
  const BizHeader({super.key, this.title, this.subtitle, this.onBack, this.trailing, this.bottom});
  final String? title;
  final String? subtitle;
  final VoidCallback? onBack;
  final List<Widget>? trailing;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final soft = IconButton.styleFrom(
      backgroundColor: z.primaryContainer,
      foregroundColor: z.primary,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
    );
    final canPop = Navigator.of(context).canPop();
    final back = onBack ?? (canPop ? () => Navigator.of(context).maybePop() : null);
    final root = back == null;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: ColoredBox(
        color: Theme.of(context).scaffoldBackgroundColor,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, ZSpace.sm),
            child: IconButtonTheme(
              data: IconButtonThemeData(style: soft),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 44),
                    child: Row(children: [
                      if (back != null) ...[
                        IconButton(
                          key: const Key('biz-back'),
                          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                          onPressed: back,
                          icon: const Icon(Icons.chevron_left),
                        ),
                        const SizedBox(width: ZSpace.sm),
                      ],
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                          if (title != null)
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(title!, style: t.titleLarge?.copyWith(color: z.ink, fontWeight: FontWeight.w800, fontSize: 23)),
                            ),
                          if (subtitle != null)
                            Text(subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodySmall?.copyWith(color: z.muted)),
                        ]),
                      ),
                      for (final action in trailing ?? const <Widget>[]) ...[const SizedBox(width: ZSpace.sm), action],
                    ]),
                  ),
                  if (root) const WorkspaceSegments(padding: EdgeInsets.only(top: ZSpace.sm)),
                  if (bottom != null) ...[const SizedBox(height: ZSpace.sm), bottom!],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bordered search field of Design V2, used inside [BizHeader].
class BizSearchField extends StatelessWidget {
  const BizSearchField({super.key, required this.controller, required this.hint, this.onChanged, this.fieldKey});
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String>? onChanged;
  final Key? fieldKey;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    OutlineInputBorder border(Color color) =>
        OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: color));
    return TextField(
      key: fieldKey,
      controller: controller,
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: Icon(Icons.search, color: z.muted),
        filled: true,
        fillColor: z.card,
        border: border(z.outline),
        enabledBorder: border(z.outline),
        focusedBorder: border(z.primary),
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
      ),
    );
  }
}

/// Rounded-top container with the elevated white look of the reference bottom bar.
class BizNavFrame extends StatelessWidget {
  const BizNavFrame({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      boxShadow: const [
        BoxShadow(
          color: BizColors.shadowStrong,
          blurRadius: 18,
          offset: Offset(0, -4),
        ),
      ],
    ),
    child: ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      child: child,
    ),
  );
}

/// Navigation bar theme of the reference: white bar, lavender pill and filled violet icon on the selected tab.
NavigationBarThemeData bizNavigationBarTheme(ZangarColors z) =>
    NavigationBarThemeData(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 76,
      indicatorColor: z.primaryContainer,
      indicatorShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          size: 28,
          color: s.contains(WidgetState.selected) ? z.primary : z.ink,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontSize: 13,
          fontWeight: s.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? z.primary : z.ink,
        ),
      ),
    );

/// Glyph for a service tile, chosen from the title keywords (the order contract has no category icon).
IconData serviceGlyph(String title) {
  final t = title.toLowerCase();
  if (t.contains('смесител') || t.contains('сантех') || t.contains('засор') || t.contains('труб') || t.contains('plumb')) {
    return Icons.plumbing;
  }
  if (t.contains('розетк') || t.contains('электр') || t.contains('автомат') || t.contains('electr')) {
    return Icons.bolt_outlined;
  }
  if (t.contains('кондиц') || t.contains('climate')) {
    return Icons.ac_unit;
  }
  if (t.contains('покраск') || t.contains('отдел') || t.contains('обои') || t.contains('paint')) {
    return Icons.format_paint_outlined;
  }
  if (t.contains('уборк') || t.contains('clean')) {
    return Icons.cleaning_services_outlined;
  }
  if (t.contains('сборк') || t.contains('мебел') || t.contains('furnit')) {
    return Icons.chair_outlined;
  }
  return Icons.build_outlined;
}

/// Drop-in replacement for a plain [AppBar] on pushed screens: [BizHeader] with a back button
/// when the route can pop.
class BizAppBar extends StatelessWidget implements PreferredSizeWidget {
  const BizAppBar({super.key, this.title, this.actions, this.subtitle, this.bottom, this.bottomHeight = 0});
  final Widget? title;
  final String? subtitle;
  final List<Widget>? actions;

  /// Content rendered below the title (filter chips); [bottomHeight] is added to the preferred height.
  final Widget? bottom;
  final double bottomHeight;

  @override
  Size get preferredSize => Size.fromHeight((subtitle == null ? 68.0 : 84.0) + (bottom == null ? 0 : bottomHeight));

  @override
  Widget build(BuildContext context) {
    final text = title is Text ? (title! as Text).data : null;
    return ClipRect(
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.15,
        child: OverflowBox(
          alignment: Alignment.topCenter,
          maxHeight: 400,
          child: SizedBox(
            height: preferredSize.height + MediaQuery.paddingOf(context).top,
            child: BizHeader(
              title: text,
              subtitle: subtitle,
              bottom: bottom,
              onBack: Navigator.of(context).canPop() ? () => Navigator.of(context).maybePop() : null,
              trailing: actions,
            ),
          ),
        ),
      ),
    );
  }
}
