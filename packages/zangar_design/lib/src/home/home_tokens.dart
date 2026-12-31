import 'package:material_ui/material_ui.dart';

import '../v2_tokens.dart';
import '../tokens.g.dart';
import '../v31_theme.dart';

/// Colours of the Client screens, from the Client Design V2 tokens (design/home-services/client/v2/).
/// Scoped to the Home components on purpose: the shared [ZangarColors] theme is used by four apps and is not changed here.
@immutable
class ZHomeColors {
  static const favorite = ZTokenClientLight.favorite;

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
    page: ZTokenClientLight.page,
    ink: ZTokenClientLight.ink,
    hint: ZTokenClientLight.hint,
    accent: ZTokenClientLight.accent,
    accentSoft: ZTokenClientLight.accentSoft,
    tile: ZTokenClientLight.tile,
    field: ZTokenClientLight.field,
    cardBorder: ZTokenClientLight.cardBorder,
    card: ZTokenClientLight.card,
    dotIdle: ZTokenClientLight.dotIdle,
    dotActive: ZTokenClientLight.dotActive,
    price: ZTokenClientLight.price,
    navBar: ZTokenClientLight.navBar,
    navIdle: ZTokenClientLight.navIdle,
    badge: ZTokenClientLight.badge,
    logoText: ZTokenClientLight.logoText,
    icon: ZTokenClientLight.icon,
    bannerGradient: [ZTokenClientLight.bannerStart, ZTokenClientLight.bannerMiddle, ZTokenClientLight.bannerEnd],
  );

  static const dark = ZHomeColors(
    page: ZTokenClientDark.page,
    ink: ZTokenClientDark.ink,
    hint: ZTokenClientDark.hint,
    accent: ZTokenClientDark.accent,
    accentSoft: ZTokenClientDark.accentSoft,
    tile: ZTokenClientDark.tile,
    field: ZTokenClientDark.field,
    cardBorder: ZTokenClientDark.cardBorder,
    card: ZTokenClientDark.card,
    dotIdle: ZTokenClientDark.dotIdle,
    dotActive: ZTokenClientDark.dotActive,
    price: ZTokenClientDark.price,
    navBar: ZTokenClientDark.navBar,
    navIdle: ZTokenClientDark.navIdle,
    badge: ZTokenClientDark.badge,
    logoText: ZTokenClientDark.logoText,
    icon: ZTokenClientDark.icon,
    bannerGradient: [ZTokenClientDark.bannerStart, ZTokenClientDark.bannerMiddle, ZTokenClientDark.bannerEnd],
  );

  /// The V2 colours of the brightness. With [zHomeFollowsV31] set, under a V3.1 theme (`zangarV31Theme`) its
  /// colours, so that screens ported to V3.1 and screens not yet ported match. [primary] and the banner gradient
  /// stay V2.
  static ZHomeColors of(BuildContext context) {
    final theme = Theme.of(context);
    final base = theme.brightness == Brightness.dark ? dark : light;
    final z = zHomeFollowsV31 ? theme.extension<ZV31>() : null;
    if (z == null) return base;
    return ZHomeColors(
      page: z.bg,
      ink: z.ink,
      hint: z.inkMuted,
      accent: z.primary,
      accentSoft: z.primarySoft,
      tile: z.surfaceAlt,
      field: z.surfaceAlt,
      cardBorder: z.divider,
      card: z.surface,
      dotIdle: z.disabledBg,
      dotActive: z.primary,
      price: z.primary,
      navBar: z.surface,
      navIdle: z.inkMuted,
      badge: z.primary,
      logoText: z.ink,
      icon: z.ink,
      bannerGradient: base.bannerGradient,
    );
  }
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

/// Whether [ZHomeColors.of] takes the colours of a V3.1 theme. An app sets it before `runApp`, together with its
/// golden images; false leaves every screen as it was.
bool zHomeFollowsV31 = false;

/// The family of [zHomeText]. An app ported to V3.1 sets it to `zV31FontFamily` before `runApp`.
String zHomeFontFamily = 'packages/zangar_design/Manrope';

/// Text style of the Home screen: Manrope (bundled with this package, variable weight) with Inter as the fallback for the glyphs Manrope lacks
/// (Kazakh letters and the tenge sign). Used only by the Home components, so no other screen changes its typography.
///
/// Literal package-prefixed family names, WITHOUT `TextStyle.package:` — with the package parameter the engine prefixes
/// `packages/zangar_design/` to the fallback entries too, so the Inter fallback never matches and the tenge sign / Kazakh
/// letters (absent from Manrope) render as missing-glyph boxes. Verified headless against all four combinations.
TextStyle zHomeText({required double size, FontWeight weight = FontWeight.w400, Color? color, double? height, double? letterSpacing}) => TextStyle(
      fontFamily: zHomeFontFamily,
      fontFamilyFallback: const ['packages/zangar_design/Inter'],
      fontSize: size,
      fontWeight: weight,
      fontVariations: [FontVariation('wght', weight.value.toDouble())],
      color: color,
      height: height,
      letterSpacing: letterSpacing,
    );
