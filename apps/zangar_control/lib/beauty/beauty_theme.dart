import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// The Design V2 surface colours (the shared V2 tokens, [ZHomeColors]) for the Beauty pages, so the design system's
/// cards, buttons and fields follow them without touching the theme of the rest of the console.
class BeautyTheme extends StatelessWidget {
  const BeautyTheme({super.key, required this.child});
  final Widget child;

  static const _compact = WidgetStatePropertyAll(Size(64, 44));

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final v2 = ZHomeColors.of(context);
    final z = ZangarColors.of(context);
    final dark = base.brightness == Brightness.dark;
    final colors = ZangarColors(
      background: v2.page,
      card: v2.card,
      ink: v2.ink,
      muted: v2.hint,
      outline: v2.cardBorder,
      skeleton: z.skeleton,
      primary: v2.accent,
      onPrimary: dark ? v2.page : v2.card,
      primaryContainer: v2.accentSoft,
      onPrimaryContainer: v2.accent,
      danger: z.danger,
      onDanger: z.onDanger,
      pending: z.pending,
      confirmed: ZStatusColors(fg: v2.accent, bg: v2.accentSoft),
      success: z.success,
      neutral: z.neutral,
    );
    return Theme(
      data: base.copyWith(
        scaffoldBackgroundColor: v2.page,
        colorScheme: base.colorScheme.copyWith(
          primary: colors.primary,
          onPrimary: colors.onPrimary,
          primaryContainer: colors.primaryContainer,
          onPrimaryContainer: colors.onPrimaryContainer,
          surface: colors.card,
          onSurfaceVariant: colors.muted,
          outline: colors.outline,
        ),
        extensions: [colors],
        appBarTheme: base.appBarTheme.copyWith(backgroundColor: v2.page),
        // The design system's buttons fill the width; here they do so only where a layout stretches them.
        filledButtonTheme: FilledButtonThemeData(style: base.filledButtonTheme.style?.copyWith(minimumSize: _compact)),
        outlinedButtonTheme: OutlinedButtonThemeData(style: base.outlinedButtonTheme.style?.copyWith(minimumSize: _compact)),
      ),
      child: Material(color: v2.page, child: child),
    );
  }
}
