import 'package:material_ui/material_ui.dart';

import '../v2_tokens.dart';

/// Colours of the Client screens, from the Client Design V2 tokens (design/home-services/client/v2/).
/// Scoped to the Home components on purpose: the shared [ZangarColors] theme is used by four apps and is not changed here.
@immutable
class ZHomeColors {
  static const favorite = Color(0xFFE11D48);

  /// V2 primary action: a flat indigo fill with white text, the same in light and dark.
  static const primary = ZV2.primary;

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
    page: Color(0xFFF8F7FC),
    ink: Color(0xFF201C31),
    hint: Color(0xFF625C72),
    accent: Color(0xFF4C32BF),
    accentSoft: Color(0xFFEFEDF9),
    tile: Color(0xFFEFEDF9),
    field: Color(0xFFEFEDF9),
    cardBorder: Color(0xFFE7E4EE),
    card: Color(0xFFFFFFFF),
    dotIdle: Color(0xFFDCD7EC),
    dotActive: Color(0xFF4C32BF),
    price: Color(0xFF4C32BF),
    navBar: Color(0xFFFFFFFF),
    navIdle: Color(0xFF625C72),
    badge: Color(0xFFD92D4A),
    logoText: Color(0xFF201C31),
    icon: Color(0xFF4C32BF),
    bannerGradient: [Color(0xFF291962), Color(0xFF5639B2), Color(0xFF7251D1)],
  );

  static const dark = ZHomeColors(
    page: Color(0xFF171522),
    ink: Color(0xFFF9F8FF),
    hint: Color(0xFFB7B0C6),
    accent: Color(0xFFB9A9FF),
    accentSoft: Color(0xFF322947),
    tile: Color(0xFF322947),
    field: Color(0xFF211E30),
    cardBorder: Color(0xFF383349),
    card: Color(0xFF242133),
    dotIdle: Color(0xFF383349),
    dotActive: Color(0xFFB9A9FF),
    price: Color(0xFFB9A9FF),
    navBar: Color(0xFF242133),
    navIdle: Color(0xFFB7B0C6),
    badge: Color(0xFFFF5C73),
    logoText: Color(0xFFF9F8FF),
    icon: Color(0xFFB9A9FF),
    bannerGradient: [Color(0xFF1D1248), Color(0xFF3D2A80), Color(0xFF503A99)],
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
