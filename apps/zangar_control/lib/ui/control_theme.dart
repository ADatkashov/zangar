import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// Control Design V2 on top of the shared theme: the owner's V2 surface colours ([ZHomeColors]) and pill-shaped
/// filter chips. It applies to this app only; the shared package theme is used by four apps and is not changed.
ThemeData controlTheme(ThemeData base) {
  final dark = base.brightness == Brightness.dark;
  final v2 = dark ? ZHomeColors.dark : ZHomeColors.light;
  final z = base.extension<ZangarColors>() ?? (dark ? ZangarColors.dark : ZangarColors.light);
  final onAccent = dark ? v2.page : v2.card;
  final colors = ZangarColors(
    background: v2.page,
    card: v2.card,
    ink: v2.ink,
    muted: v2.hint,
    outline: v2.cardBorder,
    skeleton: z.skeleton,
    primary: v2.accent,
    onPrimary: onAccent,
    primaryContainer: v2.accentSoft,
    onPrimaryContainer: v2.accent,
    danger: z.danger,
    onDanger: z.onDanger,
    pending: z.pending,
    confirmed: ZStatusColors(fg: v2.accent, bg: v2.accentSoft),
    success: z.success,
    neutral: z.neutral,
  );
  return base.copyWith(
    scaffoldBackgroundColor: v2.page,
    canvasColor: v2.page,
    dividerColor: v2.cardBorder,
    colorScheme: base.colorScheme.copyWith(
      primary: colors.primary,
      onPrimary: colors.onPrimary,
      primaryContainer: colors.primaryContainer,
      onPrimaryContainer: colors.onPrimaryContainer,
      secondaryContainer: colors.primaryContainer,
      onSecondaryContainer: colors.onPrimaryContainer,
      surface: colors.card,
      onSurface: colors.ink,
      onSurfaceVariant: colors.muted,
      outline: colors.outline,
    ),
    extensions: [colors],
    appBarTheme: base.appBarTheme.copyWith(backgroundColor: v2.page),
    chipTheme: base.chipTheme.copyWith(
      shape: const StadiumBorder(),
      showCheckmark: false,
      color: WidgetStateColor.resolveWith((states) => states.contains(WidgetState.selected) ? v2.accent : v2.card),
      side: BorderSide(color: v2.cardBorder),
      labelStyle: (base.textTheme.bodySmall ?? const TextStyle()).copyWith(
        fontWeight: FontWeight.w600,
        color: WidgetStateColor.resolveWith((states) => states.contains(WidgetState.selected) ? onAccent : v2.ink),
      ),
    ),
  );
}
