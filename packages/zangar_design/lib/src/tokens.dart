import 'package:material_ui/material_ui.dart';

import 'tokens.g.dart';

// Values come from tokens/tokens.json through scripts/design_tokens.py; change them there, not here.

/// Spacing, radius, touch target and motion tokens (TOKENS.md section 4).
class ZSpace {
  ZSpace._();
  static const xs = ZTokenSpace.xs, sm = ZTokenSpace.sm, md = ZTokenSpace.md, lg = ZTokenSpace.lg, xl = ZTokenSpace.xl;
  static const radius = ZTokenRadius.md;
  static const radiusLarge = ZTokenRadius.lg;
  static const sheetRadius = ZTokenRadius.sheet;
  static const minTarget = ZTokenSize.minTarget;
}

class ZMotion {
  ZMotion._();
  static const state = ZTokenDuration.state;
  static const enter = ZTokenDuration.enter;
  static const sheet = ZTokenDuration.sheet;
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
    background: ZTokenCoreLight.background,
    card: ZTokenCoreLight.card,
    ink: ZTokenCoreLight.ink,
    muted: ZTokenCoreLight.muted,
    outline: ZTokenCoreLight.outline,
    skeleton: ZTokenCoreLight.skeleton,
    primary: ZTokenCoreLight.primary,
    onPrimary: ZTokenCoreLight.onPrimary,
    primaryContainer: ZTokenCoreLight.primaryContainer,
    onPrimaryContainer: ZTokenCoreLight.onPrimaryContainer,
    danger: ZTokenCoreLight.danger,
    onDanger: ZTokenCoreLight.onDanger,
    pending: ZStatusColors(fg: ZTokenCoreLight.pendingFg, bg: ZTokenCoreLight.pendingBg),
    confirmed: ZStatusColors(fg: ZTokenCoreLight.confirmedFg, bg: ZTokenCoreLight.confirmedBg),
    success: ZStatusColors(fg: ZTokenCoreLight.successFg, bg: ZTokenCoreLight.successBg),
    neutral: ZStatusColors(fg: ZTokenCoreLight.neutralFg, bg: ZTokenCoreLight.neutralBg),
  );

  static const dark = ZangarColors(
    background: ZTokenCoreDark.background,
    card: ZTokenCoreDark.card,
    ink: ZTokenCoreDark.ink,
    muted: ZTokenCoreDark.muted,
    outline: ZTokenCoreDark.outline,
    skeleton: ZTokenCoreDark.skeleton,
    primary: ZTokenCoreDark.primary,
    onPrimary: ZTokenCoreDark.onPrimary,
    primaryContainer: ZTokenCoreDark.primaryContainer,
    onPrimaryContainer: ZTokenCoreDark.onPrimaryContainer,
    danger: ZTokenCoreDark.danger,
    onDanger: ZTokenCoreDark.onDanger,
    pending: ZStatusColors(fg: ZTokenCoreDark.pendingFg, bg: ZTokenCoreDark.pendingBg),
    confirmed: ZStatusColors(fg: ZTokenCoreDark.confirmedFg, bg: ZTokenCoreDark.confirmedBg),
    success: ZStatusColors(fg: ZTokenCoreDark.successFg, bg: ZTokenCoreDark.successBg),
    neutral: ZStatusColors(fg: ZTokenCoreDark.neutralFg, bg: ZTokenCoreDark.neutralBg),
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
