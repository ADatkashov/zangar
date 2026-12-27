import 'package:material_ui/material_ui.dart';

/// Pro design-reference palette (owner JPEGs in design/home-services/pro). App-local on purpose:
/// shared tokens and the other apps keep their themes.
class ProPalette {
  const ProPalette._();

  static const cream = Color(0xFFFBF6EF);
  static const emerald = Color(0xFF047857);
  static const emeraldBright = Color(0xFF0A8A5C);
  static const tileLight = Color(0xFFE7F4EA);
  static const tileDark = Color(0xFF173325);
  static const navIndicatorLight = Color(0xFFD7F2E1);
  static const navIndicatorDark = Color(0xFF14412E);
  static const switchTrack = Color(0xFF41C95A);
  static const badgeRed = Color(0xFFFF3B30);

  /// Darker and lighter steps of the emerald ramp (header gradients, dark-theme accents).
  static const emeraldDeep = Color(0xFF065F46);
  static const emeraldMid = Color(0xFF059669);
  static const emeraldMint = Color(0xFF34D399);

  /// Fill of the solid action buttons.
  static const action = Color(0xFF028156);

  /// Selected day and accents of the schedule screens.
  static const forest = Color(0xFF007048);

  /// Light mint surfaces.
  static const tileMint = Color(0xFFE3F6EB);
  static const tileSelected = Color(0xFFDDF4E6);
  static const tileSoft = Color(0xFFD9F2E4);

  /// Rating stars and warnings.
  static const amber = Color(0xFFF59E0B);

  static const dangerTintLight = Color(0xFFFDE6E4);
  static const dangerTintDark = Color(0xFF3A1A20);
  static const weekendRed = Color(0xFFD33B33);
  static const alertRed = Color(0xFFD92D20);

  static Color tile(bool dark) => dark ? tileDark : tileLight;
}
