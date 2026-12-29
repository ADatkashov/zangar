import 'package:material_ui/material_ui.dart';

/// Design V2 values shared by the four apps, taken from the owner prototypes (design/home-services/*/v2/).
/// Sizes are logical pixels. Page, accent, soft and line colours live in `ZHomeColors`
/// (`page`, `accent`, `accentSoft`, `cardBorder`), with their dark variants.
abstract final class ZV2 {
  /// Flat primary action, white text, the same in light and dark.
  static const primary = Color(0xFF452DB6);

  /// The bar on the leading edge of an appointment card.
  static const accentLine = Color(0xFF7459D7);
  static const accentLineWidth = 4.0;

  static const cardRadius = 17.0;
  static const heroRadius = 20.0;
  static const buttonRadius = 13.0;

  /// Violet hero card; white text.
  static const heroGradient = LinearGradient(
    begin: Alignment(-1, -0.6),
    end: Alignment(1, 0.6),
    colors: [Color(0xFF291962), Color(0xFF5639B2), Color(0xFF7251D1)],
    stops: [0, 0.78, 1],
  );

  /// Green hero card (money, "online"); white text.
  static const moneyGradient = LinearGradient(
    begin: Alignment(-1, -0.6),
    end: Alignment(1, 0.6),
    colors: [Color(0xFF115B46), Color(0xFF19865E), Color(0xFF38A47F)],
    stops: [0, 0.75, 1],
  );
}
