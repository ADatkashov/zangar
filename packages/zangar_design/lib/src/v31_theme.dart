// V3.1 theme foundations. Colours and radii come from tokens.json (read from the Figma `V3/*` variables); text styles
// from the V3.1 text styles read on 2026-12-31. The design is NOT accepted yet and frames may still change.
// Opt-in: nothing uses it until a screen is ported.
import 'package:material_ui/material_ui.dart';

import 'tokens.g.dart';

/// Shape and colour family: the consumer app, or the work apps (Business, Pro, Control).
enum ZV31Family { client, work }

/// The V3.1 colour variables and radii that Material's [ColorScheme] has no slot for.
@immutable
class ZV31 extends ThemeExtension<ZV31> {
  const ZV31({
    required this.bg,
    required this.surface,
    required this.surfaceAlt,
    required this.ink,
    required this.inkMuted,
    required this.primary,
    required this.onPrimary,
    required this.primarySoft,
    required this.onPrimarySoft,
    required this.accent,
    required this.accentSoft,
    required this.onAccentSoft,
    required this.divider,
    required this.controlBorder,
    required this.successFg,
    required this.successBg,
    required this.warningFg,
    required this.warningBg,
    required this.dangerFg,
    required this.dangerBg,
    required this.online,
    required this.inverse,
    required this.onInverse,
    required this.onInverseMuted,
    required this.disabledBg,
    required this.disabledInk,
    required this.accentText,
    required this.radiusTag,
    required this.radiusChip,
    required this.radiusThumb,
    required this.radiusControl,
    required this.radiusCard,
    required this.radiusMedia,
    required this.radiusSheet,
    required this.radiusFull,
  });

  final Color bg;
  final Color surface;
  final Color surfaceAlt;
  final Color ink;
  final Color inkMuted;
  final Color primary;
  final Color onPrimary;
  final Color primarySoft;
  final Color onPrimarySoft;
  final Color accent;
  final Color accentSoft;
  final Color onAccentSoft;
  final Color divider;
  final Color controlBorder;
  final Color successFg;
  final Color successBg;
  final Color warningFg;
  final Color warningBg;
  final Color dangerFg;
  final Color dangerBg;
  final Color online;
  final Color inverse;
  final Color onInverse;
  final Color onInverseMuted;
  final Color disabledBg;
  final Color disabledInk;
  final Color accentText;
  final double radiusTag;
  final double radiusChip;
  final double radiusThumb;
  final double radiusControl;
  final double radiusCard;
  final double radiusMedia;
  final double radiusSheet;
  final double radiusFull;

  /// The extension of the current theme; only valid under [zangarV31Theme].
  /// Figma `V3/elevation/dock`: the client ink at 7 %, offset (0, -6), blur 20, spread -6.
  static final dockShadow = [
    BoxShadow(
      color: clientLight.ink.withValues(alpha: 0.07),
      offset: const Offset(0, -6),
      blurRadius: 20,
      spreadRadius: -6,
    ),
  ];

  /// Figma `V3/elevation/card`: the client ink at 5 % (0, 2, blur 6) and 7 % (0, 10, blur 28, spread -8).
  static final cardShadow = [
    BoxShadow(color: clientLight.ink.withValues(alpha: 0.05), offset: const Offset(0, 2), blurRadius: 6),
    BoxShadow(
      color: clientLight.ink.withValues(alpha: 0.07),
      offset: const Offset(0, 10),
      blurRadius: 28,
      spreadRadius: -8,
    ),
  ];

  static ZV31 of(BuildContext context) => Theme.of(context).extension<ZV31>()!;

  static const clientLight = ZV31(
    bg: ZTokenV31ClientLight.bg,
    surface: ZTokenV31ClientLight.surface,
    surfaceAlt: ZTokenV31ClientLight.surfaceAlt,
    ink: ZTokenV31ClientLight.ink,
    inkMuted: ZTokenV31ClientLight.inkMuted,
    primary: ZTokenV31ClientLight.primary,
    onPrimary: ZTokenV31ClientLight.onPrimary,
    primarySoft: ZTokenV31ClientLight.primarySoft,
    onPrimarySoft: ZTokenV31ClientLight.onPrimarySoft,
    accent: ZTokenV31ClientLight.accent,
    accentSoft: ZTokenV31ClientLight.accentSoft,
    onAccentSoft: ZTokenV31ClientLight.onAccentSoft,
    divider: ZTokenV31ClientLight.divider,
    controlBorder: ZTokenV31ClientLight.controlBorder,
    successFg: ZTokenV31ClientLight.successFg,
    successBg: ZTokenV31ClientLight.successBg,
    warningFg: ZTokenV31ClientLight.warningFg,
    warningBg: ZTokenV31ClientLight.warningBg,
    dangerFg: ZTokenV31ClientLight.dangerFg,
    dangerBg: ZTokenV31ClientLight.dangerBg,
    online: ZTokenV31ClientLight.online,
    inverse: ZTokenV31ClientLight.inverse,
    onInverse: ZTokenV31ClientLight.onInverse,
    onInverseMuted: ZTokenV31ClientLight.onInverseMuted,
    disabledBg: ZTokenV31ClientLight.disabledBg,
    disabledInk: ZTokenV31ClientLight.disabledInk,
    accentText: ZTokenV31ClientLight.accentText,
    radiusTag: ZTokenComponent.v31ClientRadiusTag,
    radiusChip: ZTokenComponent.v31ClientRadiusChip,
    radiusThumb: ZTokenComponent.v31ClientRadiusThumb,
    radiusControl: ZTokenComponent.v31ClientRadiusControl,
    radiusCard: ZTokenComponent.v31ClientRadiusCard,
    radiusMedia: ZTokenComponent.v31ClientRadiusMedia,
    radiusSheet: ZTokenComponent.v31ClientRadiusSheet,
    radiusFull: ZTokenComponent.v31ClientRadiusFull,
  );
  static const clientDark = ZV31(
    bg: ZTokenV31ClientDark.bg,
    surface: ZTokenV31ClientDark.surface,
    surfaceAlt: ZTokenV31ClientDark.surfaceAlt,
    ink: ZTokenV31ClientDark.ink,
    inkMuted: ZTokenV31ClientDark.inkMuted,
    primary: ZTokenV31ClientDark.primary,
    onPrimary: ZTokenV31ClientDark.onPrimary,
    primarySoft: ZTokenV31ClientDark.primarySoft,
    onPrimarySoft: ZTokenV31ClientDark.onPrimarySoft,
    accent: ZTokenV31ClientDark.accent,
    accentSoft: ZTokenV31ClientDark.accentSoft,
    onAccentSoft: ZTokenV31ClientDark.onAccentSoft,
    divider: ZTokenV31ClientDark.divider,
    controlBorder: ZTokenV31ClientDark.controlBorder,
    successFg: ZTokenV31ClientDark.successFg,
    successBg: ZTokenV31ClientDark.successBg,
    warningFg: ZTokenV31ClientDark.warningFg,
    warningBg: ZTokenV31ClientDark.warningBg,
    dangerFg: ZTokenV31ClientDark.dangerFg,
    dangerBg: ZTokenV31ClientDark.dangerBg,
    online: ZTokenV31ClientDark.online,
    inverse: ZTokenV31ClientDark.inverse,
    onInverse: ZTokenV31ClientDark.onInverse,
    onInverseMuted: ZTokenV31ClientDark.onInverseMuted,
    disabledBg: ZTokenV31ClientDark.disabledBg,
    disabledInk: ZTokenV31ClientDark.disabledInk,
    accentText: ZTokenV31ClientDark.accentText,
    radiusTag: ZTokenComponent.v31ClientRadiusTag,
    radiusChip: ZTokenComponent.v31ClientRadiusChip,
    radiusThumb: ZTokenComponent.v31ClientRadiusThumb,
    radiusControl: ZTokenComponent.v31ClientRadiusControl,
    radiusCard: ZTokenComponent.v31ClientRadiusCard,
    radiusMedia: ZTokenComponent.v31ClientRadiusMedia,
    radiusSheet: ZTokenComponent.v31ClientRadiusSheet,
    radiusFull: ZTokenComponent.v31ClientRadiusFull,
  );
  static const workLight = ZV31(
    bg: ZTokenV31WorkLight.bg,
    surface: ZTokenV31WorkLight.surface,
    surfaceAlt: ZTokenV31WorkLight.surfaceAlt,
    ink: ZTokenV31WorkLight.ink,
    inkMuted: ZTokenV31WorkLight.inkMuted,
    primary: ZTokenV31WorkLight.primary,
    onPrimary: ZTokenV31WorkLight.onPrimary,
    primarySoft: ZTokenV31WorkLight.primarySoft,
    onPrimarySoft: ZTokenV31WorkLight.onPrimarySoft,
    accent: ZTokenV31WorkLight.accent,
    accentSoft: ZTokenV31WorkLight.accentSoft,
    onAccentSoft: ZTokenV31WorkLight.onAccentSoft,
    divider: ZTokenV31WorkLight.divider,
    controlBorder: ZTokenV31WorkLight.controlBorder,
    successFg: ZTokenV31WorkLight.successFg,
    successBg: ZTokenV31WorkLight.successBg,
    warningFg: ZTokenV31WorkLight.warningFg,
    warningBg: ZTokenV31WorkLight.warningBg,
    dangerFg: ZTokenV31WorkLight.dangerFg,
    dangerBg: ZTokenV31WorkLight.dangerBg,
    online: ZTokenV31WorkLight.online,
    inverse: ZTokenV31WorkLight.inverse,
    onInverse: ZTokenV31WorkLight.onInverse,
    onInverseMuted: ZTokenV31WorkLight.onInverseMuted,
    disabledBg: ZTokenV31WorkLight.disabledBg,
    disabledInk: ZTokenV31WorkLight.disabledInk,
    accentText: ZTokenV31WorkLight.accentText,
    radiusTag: ZTokenComponent.v31WorkRadiusTag,
    radiusChip: ZTokenComponent.v31WorkRadiusChip,
    radiusThumb: ZTokenComponent.v31WorkRadiusThumb,
    radiusControl: ZTokenComponent.v31WorkRadiusControl,
    radiusCard: ZTokenComponent.v31WorkRadiusCard,
    radiusMedia: ZTokenComponent.v31WorkRadiusMedia,
    radiusSheet: ZTokenComponent.v31WorkRadiusSheet,
    radiusFull: ZTokenComponent.v31WorkRadiusFull,
  );
  static const workDark = ZV31(
    bg: ZTokenV31WorkDark.bg,
    surface: ZTokenV31WorkDark.surface,
    surfaceAlt: ZTokenV31WorkDark.surfaceAlt,
    ink: ZTokenV31WorkDark.ink,
    inkMuted: ZTokenV31WorkDark.inkMuted,
    primary: ZTokenV31WorkDark.primary,
    onPrimary: ZTokenV31WorkDark.onPrimary,
    primarySoft: ZTokenV31WorkDark.primarySoft,
    onPrimarySoft: ZTokenV31WorkDark.onPrimarySoft,
    accent: ZTokenV31WorkDark.accent,
    accentSoft: ZTokenV31WorkDark.accentSoft,
    onAccentSoft: ZTokenV31WorkDark.onAccentSoft,
    divider: ZTokenV31WorkDark.divider,
    controlBorder: ZTokenV31WorkDark.controlBorder,
    successFg: ZTokenV31WorkDark.successFg,
    successBg: ZTokenV31WorkDark.successBg,
    warningFg: ZTokenV31WorkDark.warningFg,
    warningBg: ZTokenV31WorkDark.warningBg,
    dangerFg: ZTokenV31WorkDark.dangerFg,
    dangerBg: ZTokenV31WorkDark.dangerBg,
    online: ZTokenV31WorkDark.online,
    inverse: ZTokenV31WorkDark.inverse,
    onInverse: ZTokenV31WorkDark.onInverse,
    onInverseMuted: ZTokenV31WorkDark.onInverseMuted,
    disabledBg: ZTokenV31WorkDark.disabledBg,
    disabledInk: ZTokenV31WorkDark.disabledInk,
    accentText: ZTokenV31WorkDark.accentText,
    radiusTag: ZTokenComponent.v31WorkRadiusTag,
    radiusChip: ZTokenComponent.v31WorkRadiusChip,
    radiusThumb: ZTokenComponent.v31WorkRadiusThumb,
    radiusControl: ZTokenComponent.v31WorkRadiusControl,
    radiusCard: ZTokenComponent.v31WorkRadiusCard,
    radiusMedia: ZTokenComponent.v31WorkRadiusMedia,
    radiusSheet: ZTokenComponent.v31WorkRadiusSheet,
    radiusFull: ZTokenComponent.v31WorkRadiusFull,
  );

  @override
  ZV31 copyWith() => this;

  @override
  ZV31 lerp(covariant ZV31? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    double d(double a, double b) => a + (b - a) * t;
    return ZV31(
      bg: c(bg, other.bg),
      surface: c(surface, other.surface),
      surfaceAlt: c(surfaceAlt, other.surfaceAlt),
      ink: c(ink, other.ink),
      inkMuted: c(inkMuted, other.inkMuted),
      primary: c(primary, other.primary),
      onPrimary: c(onPrimary, other.onPrimary),
      primarySoft: c(primarySoft, other.primarySoft),
      onPrimarySoft: c(onPrimarySoft, other.onPrimarySoft),
      accent: c(accent, other.accent),
      accentSoft: c(accentSoft, other.accentSoft),
      onAccentSoft: c(onAccentSoft, other.onAccentSoft),
      divider: c(divider, other.divider),
      controlBorder: c(controlBorder, other.controlBorder),
      successFg: c(successFg, other.successFg),
      successBg: c(successBg, other.successBg),
      warningFg: c(warningFg, other.warningFg),
      warningBg: c(warningBg, other.warningBg),
      dangerFg: c(dangerFg, other.dangerFg),
      dangerBg: c(dangerBg, other.dangerBg),
      online: c(online, other.online),
      inverse: c(inverse, other.inverse),
      onInverse: c(onInverse, other.onInverse),
      onInverseMuted: c(onInverseMuted, other.onInverseMuted),
      disabledBg: c(disabledBg, other.disabledBg),
      disabledInk: c(disabledInk, other.disabledInk),
      accentText: c(accentText, other.accentText),
      radiusTag: d(radiusTag, other.radiusTag),
      radiusChip: d(radiusChip, other.radiusChip),
      radiusThumb: d(radiusThumb, other.radiusThumb),
      radiusControl: d(radiusControl, other.radiusControl),
      radiusCard: d(radiusCard, other.radiusCard),
      radiusMedia: d(radiusMedia, other.radiusMedia),
      radiusSheet: d(radiusSheet, other.radiusSheet),
      radiusFull: d(radiusFull, other.radiusFull),
    );
  }
}

const _golos = zV31FontFamily;

/// Material theme for V3.1 screens. Put it on a ported screen (`Theme(data: ...)`) or on the whole app.
ThemeData zangarV31Theme(ZV31Family family, Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final z = switch (family) {
    ZV31Family.client => dark ? ZV31.clientDark : ZV31.clientLight,
    ZV31Family.work => dark ? ZV31.workDark : ZV31.workLight,
  };
  final scheme = ColorScheme.fromSeed(seedColor: ZV31.clientLight.primary, brightness: brightness).copyWith(
    primary: z.primary,
    onPrimary: z.onPrimary,
    primaryContainer: z.primarySoft,
    onPrimaryContainer: z.onPrimarySoft,
    secondaryContainer: z.primarySoft,
    onSecondaryContainer: z.onPrimarySoft,
    surface: z.surface,
    onSurface: z.ink,
    onSurfaceVariant: z.inkMuted,
    surfaceContainerHighest: z.surfaceAlt,
    outline: z.controlBorder,
    outlineVariant: z.divider,
    error: z.dangerFg,
    onError: z.surface,
    errorContainer: z.dangerBg,
    onErrorContainer: z.dangerFg,
    inverseSurface: z.inverse,
    onInverseSurface: z.onInverse,
  );
  TextStyle ink(TextStyle s) => s.copyWith(color: z.ink);
  TextStyle muted(TextStyle s) => s.copyWith(color: z.inkMuted);
  final text = TextTheme(
    displayLarge: ink(ZV31Text.display),
    displayMedium: ink(ZV31Text.displayXl),
    displaySmall: ink(ZV31Text.headline),
    headlineLarge: ink(ZV31Text.headline),
    headlineMedium: ink(ZV31Text.headline),
    headlineSmall: ink(ZV31Text.title),
    titleLarge: ink(ZV31Text.title),
    titleMedium: ink(ZV31Text.section),
    titleSmall: ink(ZV31Text.subtitle),
    bodyLarge: ink(ZV31Text.body),
    bodyMedium: ink(ZV31Text.body),
    bodySmall: muted(ZV31Text.caption),
    labelLarge: ink(ZV31Text.labelLg),
    labelMedium: ink(ZV31Text.label),
    labelSmall: muted(ZV31Text.micro),
  );
  RoundedRectangleBorder round(double r) => RoundedRectangleBorder(borderRadius: BorderRadius.circular(r));
  OutlineInputBorder field(Color color, [double width = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(z.radiusControl),
    borderSide: BorderSide(color: color, width: width),
  );
  final button = ButtonStyle(
    minimumSize: const WidgetStatePropertyAll(Size(48, 56)),
    textStyle: const WidgetStatePropertyAll(ZV31Text.labelLg),
    shape: WidgetStatePropertyAll(round(z.radiusControl)),
  );
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: z.bg,
    fontFamily: _golos,
    textTheme: text,
    extensions: [z],
    dividerTheme: DividerThemeData(color: z.divider, thickness: 1, space: 1),
    appBarTheme: AppBarTheme(backgroundColor: z.bg, foregroundColor: z.ink, elevation: 0, scrolledUnderElevation: 0),
    cardTheme: CardThemeData(color: z.surface, elevation: 0, margin: EdgeInsets.zero, shape: round(z.radiusCard)),
    filledButtonTheme: FilledButtonThemeData(
      style: button.copyWith(
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.disabled) ? z.disabledBg : z.primary,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.disabled) ? z.disabledInk : z.onPrimary,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: button.copyWith(
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.disabled) ? z.disabledInk : z.ink,
        ),
        side: WidgetStateProperty.resolveWith(
          (s) => BorderSide(color: s.contains(WidgetState.disabled) ? z.divider : z.controlBorder),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: button.copyWith(minimumSize: const WidgetStatePropertyAll(Size(48, 48))),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: z.surface,
      enabledBorder: field(z.controlBorder),
      focusedBorder: field(z.primary, 2),
      errorBorder: field(z.dangerFg),
      focusedErrorBorder: field(z.dangerFg, 2),
      disabledBorder: field(z.divider),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: z.surfaceAlt,
      selectedColor: z.primarySoft,
      shape: round(z.radiusChip),
      side: BorderSide.none,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: z.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(z.radiusSheet))),
    ),
    dialogTheme: DialogThemeData(backgroundColor: z.surface, shape: round(z.radiusSheet)),
  );
}
