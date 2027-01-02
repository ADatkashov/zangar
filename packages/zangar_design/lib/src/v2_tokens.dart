import 'package:material_ui/material_ui.dart';

/// Design V2 values shared by the four apps, taken from the owner prototypes (design/home-services/*/v2/).
/// Sizes are logical pixels. Page, accent, soft and line colours live in `ZHomeColors`
/// (`page`, `accent`, `accentSoft`, `cardBorder`), with their dark variants.
abstract final class ZV2 {
  /// Flat primary action, white text, the same in light and dark.
  static const primary = Color(0xFF452DB6);

  static const cardRadius = 17.0;
  static const buttonRadius = 13.0;
}
