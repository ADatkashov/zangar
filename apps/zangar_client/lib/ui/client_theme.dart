import 'package:material_ui/material_ui.dart';
import 'package:zangar_chat/zangar_chat.dart';
import 'package:zangar_design/zangar_design.dart';

/// The V3.1 client theme of the whole app. The older `ZangarColors` extension is filled from the same V3.1
/// colours, so a screen that still reads it follows the new design in both brightnesses.
ThemeData clientTheme(Brightness brightness) => brightness == Brightness.dark ? _dark : _light;

final _light = _build(Brightness.light);
final _dark = _build(Brightness.dark);

ThemeData _build(Brightness brightness) {
  // The older shared widgets (ZHomeColors, zHomeText) follow V3.1 too. Set here rather than in main() so
  // that tests and captures, which build the same theme, draw what the app draws.
  zHomeFollowsV31 = true;
  zHomeFontFamily = zV31FontFamily;
  final theme = zangarV31Theme(ZV31Family.client, brightness);
  final z = theme.extension<ZV31>()!;
  final colors = ZangarColors(
    background: z.bg,
    card: z.surface,
    ink: z.ink,
    muted: z.inkMuted,
    outline: z.divider,
    skeleton: z.surfaceAlt,
    primary: z.primary,
    onPrimary: z.onPrimary,
    primaryContainer: z.primarySoft,
    onPrimaryContainer: z.onPrimarySoft,
    danger: z.dangerFg,
    onDanger: z.surface,
    pending: ZStatusColors(fg: z.warningFg, bg: z.warningBg),
    confirmed: ZStatusColors(fg: z.onPrimarySoft, bg: z.primarySoft),
    success: ZStatusColors(fg: z.successFg, bg: z.successBg),
    neutral: ZStatusColors(fg: z.inkMuted, bg: z.surfaceAlt),
  );
  return theme.copyWith(extensions: [z, colors, const ChatSoftLook()]);
}
