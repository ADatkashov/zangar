import 'package:material_ui/material_ui.dart';

/// Spacing, radius, touch target and motion tokens (TOKENS.md section 4).
class ZSpace {
  ZSpace._();
  static const xs = 4.0, sm = 8.0, md = 16.0, lg = 24.0, xl = 32.0;
  static const radius = 12.0;
  static const radiusLarge = 16.0;
  static const sheetRadius = 24.0;
  static const minTarget = 48.0;
}

class ZMotion {
  ZMotion._();
  static const state = Duration(milliseconds: 120);
  static const enter = Duration(milliseconds: 200);
  static const sheet = Duration(milliseconds: 300);
  static const standard = Cubic(0.2, 0, 0, 1);
  static const exit = Cubic(0.4, 0, 1, 1);
}

/// Foreground/background pair for a status badge.
@immutable
class ZStatusColors {
  const ZStatusColors({required this.fg, required this.bg});
  final Color fg;
  final Color bg;
  static ZStatusColors lerp(ZStatusColors a, ZStatusColors b, double t) =>
      ZStatusColors(
        fg: Color.lerp(a.fg, b.fg, t)!,
        bg: Color.lerp(a.bg, b.bg, t)!,
      );
}

/// Colour tokens that Material's ColorScheme does not express. Reach them with `ZangarColors.of(context)`.
/// Values for light come from TOKENS.md section 1; for dark from the Stitch dark design system (section 2).
/// Dark status pairs other than the Stitch-generated ones are PROPOSALS, pending owner approval.
@immutable
class ZangarColors extends ThemeExtension<ZangarColors> {
  const ZangarColors({
    required this.background,
    required this.card,
    required this.ink,
    required this.muted,
    required this.outline,
    required this.skeleton,
    required this.primary,
    required this.onPrimary,
    required this.primaryContainer,
    required this.onPrimaryContainer,
    required this.danger,
    required this.onDanger,
    required this.pending,
    required this.confirmed,
    required this.success,
    required this.neutral,
  });

  final Color background;
  final Color card;
  final Color ink;
  final Color muted;
  final Color outline;
  final Color skeleton;
  final Color primary;
  final Color onPrimary;
  final Color primaryContainer;
  final Color onPrimaryContainer;
  final Color danger;
  final Color onDanger;
  final ZStatusColors pending;
  final ZStatusColors confirmed;
  final ZStatusColors success;
  final ZStatusColors neutral;

  static const light = ZangarColors(
    background: Color(0xFFFAF7F2),
    card: Color(0xFFFFFFFF),
    ink: Color(0xFF1A1C1E),
    muted: Color(0xFF6B7280),
    outline: Color(0xFFDDD6CA),
    skeleton: Color(0xFFEAE6DC),
    primary: Color(0xFF3730A3),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFEEF0FF),
    onPrimaryContainer: Color(0xFF3730A3),
    danger: Color(0xFFB91C1C),
    onDanger: Color(0xFFFFFFFF),
    pending: ZStatusColors(fg: Color(0xFF92400E), bg: Color(0xFFFFFBEB)),
    confirmed: ZStatusColors(fg: Color(0xFF3730A3), bg: Color(0xFFEEF0FF)),
    success: ZStatusColors(fg: Color(0xFF065F46), bg: Color(0xFFECFDF5)),
    neutral: ZStatusColors(fg: Color(0xFF4B5563), bg: Color(0xFFF3F4F6)),
  );

  static const dark = ZangarColors(
    background: Color(0xFF0D0E13),
    card: Color(0xFF171922),
    ink: Color(0xFFE2E4F7),
    muted: Color(0xFFA8AABC),
    outline: Color(0xFF444756),
    skeleton: Color(0xFF222533),
    primary: Color(0xFFB8C4FF),
    onPrimary: Color(0xFF2C3B7B),
    primaryContainer: Color(0xFF334282),
    onPrimaryContainer: Color(0xFFC5CEFF),
    danger: Color(0xFFEC7C8A),
    onDanger: Color(0xFF490013),
    pending: ZStatusColors(fg: Color(0xFFFBBF24), bg: Color(0xFF3A2A08)),
    confirmed: ZStatusColors(fg: Color(0xFFC5CEFF), bg: Color(0xFF334282)),
    success: ZStatusColors(fg: Color(0xFF6EE7B7), bg: Color(0xFF0B3B2C)),
    neutral: ZStatusColors(fg: Color(0xFFA8AABC), bg: Color(0xFF222533)),
  );

  static ZangarColors of(BuildContext context) =>
      Theme.of(context).extension<ZangarColors>() ?? light;

  @override
  ZangarColors copyWith() => this;

  @override
  ZangarColors lerp(ThemeExtension<ZangarColors>? other, double t) {
    if (other is! ZangarColors) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    ZStatusColors s(ZStatusColors a, ZStatusColors b) =>
        ZStatusColors.lerp(a, b, t);
    return ZangarColors(
      background: c(background, other.background),
      card: c(card, other.card),
      ink: c(ink, other.ink),
      muted: c(muted, other.muted),
      outline: c(outline, other.outline),
      skeleton: c(skeleton, other.skeleton),
      primary: c(primary, other.primary),
      onPrimary: c(onPrimary, other.onPrimary),
      primaryContainer: c(primaryContainer, other.primaryContainer),
      onPrimaryContainer: c(onPrimaryContainer, other.onPrimaryContainer),
      danger: c(danger, other.danger),
      onDanger: c(onDanger, other.onDanger),
      pending: s(pending, other.pending),
      confirmed: s(confirmed, other.confirmed),
      success: s(success, other.success),
      neutral: s(neutral, other.neutral),
    );
  }
}
