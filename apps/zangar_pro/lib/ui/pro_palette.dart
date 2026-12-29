import 'package:material_ui/material_ui.dart';

/// Pro colours of Design V2 (design/home-services/pro/v2): indigo accent on a cool ground, green kept for
/// «online» and success. The values are those of the V2 tokens in `zangar_design` (`ZHomeColors`), repeated here
/// because the widgets need them as constants. App-local: shared tokens and the other apps keep their themes.
class ProPalette {
  const ProPalette._();

  static const page = Color(0xFFF8F7FC);
  static const ink = Color(0xFF201C31);
  static const muted = Color(0xFF625C72);
  static const line = Color(0xFFE7E4EE);

  static const accent = Color(0xFF4C32BF);
  static const accentBright = Color(0xFF5B40CF);
  static const accentDeep = Color(0xFF34217F);
  static const accentMid = Color(0xFF6244C9);
  static const accentDark = Color(0xFFB9A9FF);
  static const accentDarkOn = Color(0xFF171522);

  static const soft = Color(0xFFEFEDF9);
  static const softDark = Color(0xFF322947);

  static const tileLight = soft;
  static const tileDark = softDark;
  static const navIndicatorLight = soft;
  static const navIndicatorDark = softDark;
  static const tileMint = soft;
  static const tileSelected = Color(0xFFE6E2F7);
  static const tileSoft = Color(0xFFE6E2F7);

  /// «On the line», success and switches that are on.
  static const onlineDeep = Color(0xFF115B46);
  static const online = Color(0xFF167550);
  static const onlineLight = Color(0xFF177A55);
  static const switchTrack = Color(0xFF38A47F);

  static const badgeRed = Color(0xFFD92D4A);

  /// Fill of the solid action buttons.
  static const action = accent;

  /// Selected day and accents of the schedule screens.
  static const forest = accent;

  /// Rating stars and warnings.
  static const amber = Color(0xFFF59E0B);

  static const dangerTintLight = Color(0xFFFDE9EE);
  static const dangerTintDark = Color(0xFF4D293B);
  static const weekendRed = Color(0xFFB64659);
  static const alertRed = Color(0xFFB64659);

  static Color tile(bool dark) => dark ? tileDark : tileLight;
}
