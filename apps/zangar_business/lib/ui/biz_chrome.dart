import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// Violet header gradient shared by every Business screen (sampled from the references).
LinearGradient bizHeaderGradient({bool dark = false}) => LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: dark
      ? const [Color(0xFF2A1068), Color(0xFF3F1C94), Color(0xFF4A2AA8)]
      : const [Color(0xFF5C2DB5), Color(0xFF7B3CEB), Color(0xFF7636EF)],
);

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

/// Violet header with the brand row, centered title/subtitle and an optional bottom slot
/// (search field, stepper, tabs). [onBack] shows the back arrow; [trailing] sits at the right.
class BizHeader extends StatelessWidget {
  const BizHeader({
    super.key,
    this.title,
    this.subtitle,
    this.onBack,
    this.trailing,
    this.bottom,
    this.leftTitle = false,
    this.compactTitle = false,
  });
  final String? title;
  final String? subtitle;
  final VoidCallback? onBack;
  final List<Widget>? trailing;
  final Widget? bottom;

  /// Left-aligned bold title (home variants) instead of centered.
  final bool leftTitle;

  /// One line, scaled down instead of wrapping (fixed-height app bars).
  final bool compactTitle;

  Widget _backButton(BuildContext context) => IconButton(
    key: const Key('biz-back'),
    tooltip: MaterialLocalizations.of(context).backButtonTooltip,
    onPressed: onBack,
    icon: const Icon(Icons.arrow_back, color: Colors.white),
  );

  Widget _titleText(BuildContext context) {
    final text = Text(
      title!,
      maxLines: compactTitle ? 1 : null,
      textAlign: leftTitle ? TextAlign.start : TextAlign.center,
      style: Theme.of(context).textTheme.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 20),
    );
    return compactTitle ? FittedBox(fit: BoxFit.scaleDown, child: text) : text;
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: bizHeaderGradient(dark: dark),
          borderRadius: const BorderRadius.vertical(
            bottom: Radius.circular(24),
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 40,
                  child: Row(
                    children: [
                      if (onBack != null && title == null)
                        _backButton(context)
                      else
                        const SizedBox(width: 8),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: MediaQuery.withNoTextScaling(
                              child: const BizBrand(),
                            ),
                          ),
                        ),
                      ),
                      if (title == null) ...?trailing,
                    ],
                  ),
                ),
                if (title != null) ...[
                  const SizedBox(height: 2),
                  // Reference: back arrow and actions share the title row.
                  Row(
                    children: [
                      if (onBack != null) _backButton(context) else const SizedBox(width: 40),
                      Expanded(child: _titleText(context)),
                      if (trailing != null)
                        ...trailing!
                      else if (onBack != null)
                        const SizedBox(width: 40),
                    ],
                  ),
                ],
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 2, 8, 0),
                    child: Text(
                      subtitle!,
                      textAlign: leftTitle ? TextAlign.start : TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(color: Colors.white.withValues(alpha: .9)),
                    ),
                  ),
                if (bottom != null) ...[
                  const SizedBox(height: 14),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: bottom,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// White rounded search field used inside [BizHeader].
class BizSearchField extends StatelessWidget {
  const BizSearchField({
    super.key,
    required this.controller,
    required this.hint,
    this.onChanged,
    this.fieldKey,
  });
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String>? onChanged;
  final Key? fieldKey;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      boxShadow: const [
        BoxShadow(
          color: Color(0x1F2A0C8C),
          blurRadius: 12,
          offset: Offset(0, 4),
        ),
      ],
    ),
    child: TextField(
      key: fieldKey,
      controller: controller,
      onChanged: onChanged,
      style: const TextStyle(color: Color(0xFF1B1B3A)),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Color(0xFF3A3A5C)),
        prefixIcon: const Icon(Icons.search, color: Color(0xFF1B1B3A)),
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        filled: false,
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
      ),
    ),
  );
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
          color: Color(0x1F2A0C8C),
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

/// Drop-in replacement for a plain [AppBar] on pushed screens: the violet [BizHeader]
/// (back arrow when the route can pop, brand lockup, centered title, trailing actions).
class BizAppBar extends StatelessWidget implements PreferredSizeWidget {
  const BizAppBar({super.key, this.title, this.actions, this.subtitle, this.bottom, this.bottomHeight = 0});
  final Widget? title;
  final String? subtitle;
  final List<Widget>? actions;

  /// Content rendered inside the violet header below the title (filter pills,
  /// refs 15/33); [bottomHeight] is added to the preferred height.
  final Widget? bottom;
  final double bottomHeight;

  @override
  Size get preferredSize => Size.fromHeight((title == null ? 72.0 : (subtitle == null ? subtitleHeight : subtitleHeight + 24)) + bottomHeight);
  static const subtitleHeight = 118.0;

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
              compactTitle: true,
              subtitle: subtitle,
              bottom: bottom,
              onBack: Navigator.of(context).canPop() ? () => Navigator.of(context).maybePop() : null,
              trailing: actions == null ? null : [IconTheme(data: const IconThemeData(color: Colors.white), child: Row(mainAxisSize: MainAxisSize.min, children: actions!))],
            ),
          ),
        ),
      ),
    );
  }
}
