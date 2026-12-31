import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// The named Pro colours, taken from the V3.1 work tokens, for widgets that need them as constants.
class ProPalette {
  const ProPalette._();

  static const page = ZTokenV31WorkLight.surfaceAlt;
  static const ink = ZTokenV31WorkLight.ink;
  static const muted = ZTokenV31WorkLight.inkMuted;
  static const line = ZTokenV31WorkLight.divider;

  static const accent = ZTokenV31WorkLight.primary;
  static const accentBright = ZTokenV31WorkLight.primary;
  static const accentDeep = ZTokenV31WorkLight.onPrimarySoft;
  static const accentMid = ZTokenV31WorkLight.primary;
  static const accentDark = ZTokenV31WorkDark.primary;
  static const accentDarkOn = ZTokenV31WorkDark.onPrimary;

  static const soft = ZTokenV31WorkLight.primarySoft;
  static const softDark = ZTokenV31WorkDark.primarySoft;

  static const tileLight = soft;
  static const tileDark = softDark;
  static const navIndicatorLight = soft;
  static const navIndicatorDark = softDark;
  static const tileMint = soft;
  static const tileSelected = soft;
  static const tileSoft = soft;

  /// «On the line», success and switches that are on.
  static const onlineDeep = ZTokenV31WorkLight.successFg;
  static const online = ZTokenV31WorkLight.online;
  static const onlineLight = ZTokenV31WorkLight.online;
  static const switchTrack = ZTokenV31WorkLight.online;

  static const badgeRed = ZTokenV31WorkLight.dangerFg;

  /// Fill of the solid action buttons.
  static const action = accent;

  /// Selected day and accents of the schedule screens.
  static const forest = accent;

  /// Rating stars and warnings.
  static const amber = ZTokenV31WorkLight.accent;

  static const dangerTintLight = ZTokenV31WorkLight.dangerBg;
  static const dangerTintDark = ZTokenV31WorkDark.dangerBg;
  static const weekendRed = ZTokenV31WorkLight.dangerFg;
  static const alertRed = ZTokenV31WorkLight.dangerFg;

  static Color tile(bool dark) => dark ? tileDark : tileLight;
}
