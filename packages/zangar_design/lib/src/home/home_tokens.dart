import 'package:material_ui/material_ui.dart';

/// Colours of the Client Home screen (light follows the approved reference; dark keeps the same structure and brand).
/// Scoped to the Home components on purpose: the shared [ZangarColors] theme is used by four apps and is not changed here.
@immutable
class ZHomeColors {
  static const favorite = Color(0xFFE11D48);

  const ZHomeColors({
    required this.page,
    required this.ink,
    required this.hint,
    required this.accent,
    required this.accentSoft,
    required this.tile,
    required this.field,
    required this.cardBorder,
    required this.card,
    required this.dotIdle,
    required this.dotActive,
    required this.price,
    required this.navBar,
    required this.navIdle,
    required this.badge,
    required this.logoText,
    required this.bannerGradient,
    required this.icon,
  });

  final Color page, ink, hint, accent, accentSoft, tile, field, cardBorder, card, dotIdle, dotActive, price, navBar, navIdle, badge, logoText, icon;
  final List<Color> bannerGradient;

  static const light = ZHomeColors(
    page: Color(0xFFFBFAFE),
    ink: Color(0xFF0B0B1E),
    hint: Color(0xFF3F3D5A),
    accent: Color(0xFF4A22E0),
    accentSoft: Color(0xFFEBE7FF),
    tile: Color(0xFFF1EFFE),
    field: Color(0xFFEFEDFB),
    cardBorder: Color(0xFFE6E2F6),
    card: Color(0xFFFFFFFF),
    dotIdle: Color(0xFFDFDBFC),
    dotActive: Color(0xFF3809E4),
    price: Color(0xFF2D1DCC),
    navBar: Color(0xFFFFFFFF),
    navIdle: Color(0xFF14142B),
    badge: Color(0xFFF91222),
    logoText: Color(0xFF1B1470),
    icon: Color(0xFF3B21C9),
    bannerGradient: [Color(0xFF1B0B7A), Color(0xFF2E1A94), Color(0xFF5A2FB0)],
  );

  static const dark = ZHomeColors(
    page: Color(0xFF0D0C17),
    ink: Color(0xFFF2F1FF),
    hint: Color(0xFFA9A7C9),
    accent: Color(0xFF9B8CFF),
    accentSoft: Color(0xFF2B2750),
    tile: Color(0xFF1A1830),
    field: Color(0xFF1B1A2E),
    cardBorder: Color(0xFF2B2A45),
    card: Color(0xFF15142A),
    dotIdle: Color(0xFF3A3764),
    dotActive: Color(0xFF9B8CFF),
    price: Color(0xFFA99DFF),
    navBar: Color(0xFF11101F),
    navIdle: Color(0xFFD7D5F2),
    badge: Color(0xFFFF4A58),
    logoText: Color(0xFFE8E6FF),
    icon: Color(0xFF9B8CFF),
    bannerGradient: [Color(0xFF120A52), Color(0xFF241468), Color(0xFF3D2680)],
  );

  static ZHomeColors of(BuildContext context) => Theme.of(context).brightness == Brightness.dark ? dark : light;
}

/// Converts reference pixels (the approved 887 px wide mock-up) into logical pixels of the current screen, so the layout keeps its
/// proportions on every width (design baseline 393 dp, clamped so very small or very large screens stay usable).
class ZHomeScale extends InheritedWidget {
  const ZHomeScale({super.key, required this.unit, required super.child});

  /// Logical pixels per reference pixel.
  final double unit;

  static const referenceWidth = 887.0;
  static const baselineDp = 393.0;

  /// [density] (default 1, unchanged for existing callers) rescales a screen whose values were tuned against a denser/larger mock-up.
  static double unitFor(double width, {double density = 1}) => (width / baselineDp).clamp(0.82, 1.3) * baselineDp / referenceWidth * density;

  static ZHomeScale of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<ZHomeScale>() ?? ZHomeScale(unit: baselineDp / referenceWidth, child: const SizedBox());

  /// Reference pixels -> logical pixels.
  double px(double referencePx) => referencePx * unit;

  @override
  bool updateShouldNotify(ZHomeScale old) => unit != old.unit;
}

extension ZHomeScaleContext on BuildContext {
  /// `context.hpx(48)` = 48 reference pixels at the current screen width.
  double hpx(double referencePx) => ZHomeScale.of(this).px(referencePx);
}

/// Text style of the Home screen: Manrope (bundled with this package, variable weight) with Inter as the fallback for the glyphs Manrope lacks
/// (Kazakh letters and the tenge sign). Used only by the Home components, so no other screen changes its typography.
///
/// Literal package-prefixed family names, WITHOUT `TextStyle.package:` — with the package parameter the engine prefixes
/// `packages/zangar_design/` to the fallback entries too, so the Inter fallback never matches and the tenge sign / Kazakh
/// letters (absent from Manrope) render as missing-glyph boxes. Verified headless against all four combinations.
TextStyle zHomeText({required double size, FontWeight weight = FontWeight.w400, Color? color, double? height, double? letterSpacing}) => TextStyle(
      fontFamily: 'packages/zangar_design/Manrope',
      fontFamilyFallback: const ['packages/zangar_design/Inter'],
      fontSize: size,
      fontWeight: weight,
      fontVariations: [FontVariation('wght', weight.value.toDouble())],
      color: color,
      height: height,
      letterSpacing: letterSpacing,
    );
