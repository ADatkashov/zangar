import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'pro_navigation.dart' show ProBackTile;

/// The V3.1 work colours in the shared colour roles the Pro widgets already read (only this app is recoloured).
ZangarColors _proColors(ZV31 v) => ZangarColors(
  background: v.bg,
  card: v.surface,
  ink: v.ink,
  muted: v.inkMuted,
  outline: v.divider,
  skeleton: v.surfaceAlt,
  primary: v.primary,
  onPrimary: v.onPrimary,
  primaryContainer: v.primarySoft,
  onPrimaryContainer: v.onPrimarySoft,
  danger: v.dangerFg,
  onDanger: v.surface,
  pending: ZStatusColors(fg: v.warningFg, bg: v.warningBg),
  confirmed: ZStatusColors(fg: v.onPrimarySoft, bg: v.primarySoft),
  success: ZStatusColors(fg: v.successFg, bg: v.successBg),
  neutral: ZStatusColors(fg: v.inkMuted, bg: v.surfaceAlt),
);

ThemeData _proTheme(Brightness brightness) {
  final base = zangarV31Theme(ZV31Family.work, brightness);
  final v = base.extension<ZV31>()!;
  final z = _proColors(v);
  return base.copyWith(
    // A left-aligned title and the back button in a soft tile.
    appBarTheme: base.appBarTheme.copyWith(
      centerTitle: false,
      titleSpacing: 12,
      titleTextStyle: ZV31Text.title.copyWith(color: v.ink),
    ),
    actionIconTheme: ActionIconThemeData(backButtonIconBuilder: (_) => const ProBackTile()),
    extensions: [v, z],
    navigationBarTheme: NavigationBarThemeData(backgroundColor: z.card, indicatorColor: z.primaryContainer, height: 68),
  );
}

/// Light theme for ZANGAR Pro.
ThemeData proLightTheme() => _proTheme(Brightness.light);

/// Dark theme for ZANGAR Pro.
ThemeData proDarkTheme() => _proTheme(Brightness.dark);
