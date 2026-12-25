import 'package:material_ui/material_ui.dart';

import '../ui/biz_colors.dart';

/// The four-petal mark from refs 02-10 in saturated violet (the header
/// BizCloverMark is painted light for violet backgrounds).
class _CloverMark extends StatelessWidget {
  const _CloverMark({this.size = 46});
  final double size;

  @override
  Widget build(BuildContext context) {
    final petalW = size / 2 - 2;
    final petalH = (size * 0.95 - 4) / 2;
    Widget p(Color c, BorderRadius r) => Container(
      width: petalW,
      height: petalH,
      decoration: BoxDecoration(color: c, borderRadius: r),
    );

    final side = petalW < petalH ? petalW : petalH;
    // Radii must sum to <= the side or Flutter rescales them into a quarter-disc.
    final big = Radius.circular(side * 0.68);
    final r = Radius.circular(side * 0.3);
    return SizedBox(
      width: size,
      height: size * 0.95,
      child: Column(
        children: [
          Row(
            children: [
              p(BizColors.brand, BorderRadius.only(topLeft: big, topRight: r, bottomLeft: r)),
              const SizedBox(width: 4),
              p(const Color(0xFFA78BFA), BorderRadius.only(topRight: big, topLeft: r, bottomRight: r)),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              p(BizColors.brand, BorderRadius.only(bottomLeft: big, topLeft: r, bottomRight: r)),
              const SizedBox(width: 4),
              p(BizColors.violetSoft, BorderRadius.only(bottomRight: big, bottomLeft: r, topRight: r)),
            ],
          ),
        ],
      ),
    );
  }
}

class OnboardingFrame extends StatelessWidget {
  const OnboardingFrame({
    super.key,
    required this.title,
    this.subtitle,
    this.onBack,
    this.swallowBack = false,
    this.compact = false,
    this.trailing,
    required this.children,
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onBack;

  /// Non-root step that is temporarily busy: system Back is ignored instead of leaving the app.
  final bool swallowBack;
  final Widget? trailing;
  final List<Widget> children;

  /// Refs 05-10: smaller mark, tighter header than the sign-in steps.
  final bool compact;

  bool get _backBesideMark => compact && onBack != null && trailing == null;

  Widget _back() => BackButton(onPressed: onBack, color: const Color(0xFF6419E8));

  /// Refs 02-10: clover mark over the wordmark, pill under it.
  Widget _brand(ThemeData theme) => Center(
    child: Column(
      children: [
        _CloverMark(size: compact ? 40 : 70),
        SizedBox(height: compact ? 4 : 8),
        Text(
          'ZANGAR',
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
            fontSize: compact ? 27 : 32,
            height: compact ? 1.15 : null,
            letterSpacing: 1,
          ),
        ),
        SizedBox(height: compact ? 3 : 5),
        DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xFF6419E8),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 16 : 38,
              vertical: compact ? 1 : 5,
            ),
            child: Text(
              'BUSINESS',
              style: theme.textTheme.labelMedium?.copyWith(
                color: Colors.white,
                fontSize: compact ? 10 : null,
                letterSpacing: 3.5,
              ),
            ),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final colors = dark
        ? const [Color(0xFF201731), Color(0xFF171023)]
        : const [Color(0xFFF5EEFF), Color(0xFFFCF8FF)];
    // System Back / gesture mirrors the in-app arrow: steps go back one step, only the first screen may leave the app.
    return PopScope(
      canPop: onBack == null && !swallowBack,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onBack?.call();
      },
      child: Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 540),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  if (!_backBesideMark) ...[
                    if (onBack != null || trailing != null)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          if (onBack != null) _back() else const SizedBox.shrink(),
                          ?trailing,
                        ],
                      ),
                    const SizedBox(height: 12),
                  ],
                  // Refs 05-10: the back arrow shares the row with the brand mark.
                  if (_backBesideMark)
                    Stack(
                      children: [
                        _brand(theme),
                        PositionedDirectional(start: -8, top: 0, child: _back()),
                      ],
                    )
                  else
                    _brand(theme),
                  SizedBox(height: compact ? 14 : 36),
                  Semantics(
                    header: true,
                    child: Text(
                      title,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        fontSize: 30,
                      ),
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 8),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: compact ? 36 : 0),
                      child: Text(
                        subtitle!,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyLarge?.copyWith(fontSize: compact ? 16 : 17, height: 1.35),
                      ),
                    ),
                  ],
                  SizedBox(height: compact ? 14 : 26),
                  ...children,
                ],
              ),
            ),
          ),
        ),
      ),
      ),
    );
  }
}

class OnboardingButton extends StatelessWidget {
  const OnboardingButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.secondary = false,
    this.iconAtEnd = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool secondary;

  /// Refs 02/04-06/10: the forward arrow follows the label.
  final bool iconAtEnd;

  @override
  Widget build(BuildContext context) {
    final color = secondary
        ? Theme.of(context).colorScheme.onSecondaryContainer
        : Colors.white;
    final enabled = onPressed != null;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(32),
          color: secondary
              ? Theme.of(context).colorScheme.secondaryContainer
              : null,
          gradient: secondary
              ? null
              : LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: enabled
                      ? const [Color(0xFF8515EA), Color(0xFF4106D4)]
                      : const [Color(0xFF66518C), Color(0xFF544475)],
                ),
        ),
        child: TextButton(
          onPressed: onPressed,
          style: TextButton.styleFrom(
            foregroundColor: color,
            disabledForegroundColor: color.withValues(alpha: .7),
            minimumSize: const Size.fromHeight(52),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null && !iconAtEnd) ...[
                Icon(icon, size: 20),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                ),
              ),
              if (icon != null && iconAtEnd) ...[
                const SizedBox(width: 8),
                Icon(icon, size: 20),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class OnboardingArt extends StatelessWidget {
  const OnboardingArt(this.name, {super.key});
  final String name;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 28, bottom: 10),
    child: Image.asset(
      'assets/onboarding/$name.png',
      height: 230,
      fit: BoxFit.contain,
      excludeFromSemantics: true,
    ),
  );
}
