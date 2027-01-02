import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// Design V2 look of the Beauty workspace: the V2 palette of `zangar_design` ([ZHomeColors]) mapped onto the colour
/// tokens the screens read, with the bundled Manrope.
ThemeData beautyTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final base = dark ? zangarDarkTheme(bundledFonts: true) : zangarLightTheme(bundledFonts: true);
  final v = dark ? ZHomeColors.dark : ZHomeColors.light;
  final t = dark ? ZangarColors.dark : ZangarColors.light;
  final z = ZangarColors(
    background: v.page,
    card: v.card,
    ink: v.ink,
    muted: v.hint,
    outline: v.cardBorder,
    skeleton: t.skeleton,
    primary: v.accent,
    onPrimary: dark ? v.page : v.card,
    primaryContainer: v.accentSoft,
    onPrimaryContainer: v.accent,
    danger: t.danger,
    onDanger: t.onDanger,
    pending: t.pending,
    confirmed: ZStatusColors(fg: v.accent, bg: v.accentSoft),
    success: t.success,
    neutral: t.neutral,
  );
  return base.copyWith(
    scaffoldBackgroundColor: z.background,
    colorScheme: base.colorScheme.copyWith(
      primary: z.primary,
      onPrimary: z.onPrimary,
      primaryContainer: z.primaryContainer,
      onPrimaryContainer: z.onPrimaryContainer,
      secondary: z.primary,
      surface: z.card,
      outline: z.outline,
    ),
    switchTheme: SwitchThemeData(
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? z.success.fg : null),
    ),
    extensions: [z],
  );
}

/// The V3.1 work theme for a ported Beauty screen; the Beauty colours stay for the shared loading and error states.
class BeautyV31Theme extends StatelessWidget {
  const BeautyV31Theme({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = zangarV31Theme(ZV31Family.work, Theme.of(context).brightness);
    return Theme(
      data: theme.copyWith(extensions: [...theme.extensions.values, ZangarColors.of(context)]),
      child: child,
    );
  }
}

/// Applies the V2 theme to a Beauty screen, whatever route it is pushed on.
class BeautyTheme extends StatelessWidget {
  const BeautyTheme({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Theme(data: beautyTheme(Theme.of(context).brightness), child: child);
}
