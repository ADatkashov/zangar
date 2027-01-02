import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// Control on the V3.1 Work theme. Screens not ported yet still read the shared [ZangarColors] roles, so those are
/// filled from the V3.1 tokens here; their layouts stay V2 until each is ported.
ThemeData controlTheme(ThemeData base) {
  final theme = zangarV31Theme(ZV31Family.work, base.brightness);
  final v = theme.extension<ZV31>()!;
  final z = base.extension<ZangarColors>() ?? (base.brightness == Brightness.dark ? ZangarColors.dark : ZangarColors.light);
  final colors = ZangarColors(
    background: v.bg,
    card: v.surface,
    ink: v.ink,
    muted: v.inkMuted,
    outline: v.divider,
    skeleton: z.skeleton,
    primary: v.primary,
    onPrimary: v.onPrimary,
    primaryContainer: v.primarySoft,
    onPrimaryContainer: v.onPrimarySoft,
    danger: v.dangerFg,
    onDanger: v.surface,
    pending: ZStatusColors(fg: v.warningFg, bg: v.warningBg),
    confirmed: ZStatusColors(fg: v.onPrimarySoft, bg: v.primarySoft),
    success: ZStatusColors(fg: v.successFg, bg: v.successBg),
    neutral: z.neutral,
  );
  return theme.copyWith(
    canvasColor: v.bg,
    dividerColor: v.divider,
    extensions: [v, colors],
    // V3.1 dark primary is a fill colour: as tab text it is below 4.5:1 on the dark background.
    tabBarTheme: theme.tabBarTheme.copyWith(labelColor: v.onPrimarySoft, indicatorColor: v.onPrimarySoft, unselectedLabelColor: v.inkMuted),
    chipTheme: theme.chipTheme.copyWith(
      showCheckmark: false,
      color: WidgetStateColor.resolveWith((states) => states.contains(WidgetState.selected) ? v.primarySoft : v.surfaceAlt),
      labelStyle: (theme.textTheme.labelMedium ?? const TextStyle()).copyWith(
        color: WidgetStateColor.resolveWith((states) => states.contains(WidgetState.selected) ? v.onPrimarySoft : v.ink),
      ),
    ),
  );
}
