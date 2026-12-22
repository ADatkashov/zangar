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

  static Color tile(bool dark) => dark ? tileDark : tileLight;
}
