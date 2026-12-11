import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Scaffold(
      key: const Key('splash'),
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: dark
                  ? const [Color(0xFF201044), Color(0xFF39177D), Color(0xFF6238A3)]
                  : const [Color(0xFF351080), Color(0xFF4B16AB), Color(0xFF8350CB)],
            ),
          ),
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                padding: const EdgeInsets.all(ZSpace.lg),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: (constraints.maxHeight - 2 * ZSpace.lg)
                        .clamp(0.0, double.infinity)
                        .toDouble(),
                  ),
                  child: Center(
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: reduceMotion ? 1.0 : 0.85, end: 1.0),
                      duration: reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 360),
                      curve: Curves.easeOut,
                      builder: (context, opacity, child) =>
                          Opacity(opacity: opacity, child: child),
                      child: const _WelcomeContent(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WelcomeContent extends StatelessWidget {
  const _WelcomeContent();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 400),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            label: 'ZANGAR Business',
            excludeSemantics: true,
            child: Column(
              children: [
                const SizedBox(
                  width: 72,
                  height: 61,
                  child: CustomPaint(painter: ZangarMarkPainter(Colors.white)),
                ),
                const SizedBox(height: ZSpace.sm),
                Text(
                  'ZANGAR',
                  textAlign: TextAlign.center,
                  style: textTheme.displaySmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: ZSpace.xs),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xFF5622AC),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: ZSpace.xs,
                      horizontal: ZSpace.md,
                    ),
                    child: Text(
                      'BUSINESS',
                      textAlign: TextAlign.center,
                      style: textTheme.labelLarge?.copyWith(
                        color: Colors.white,
                        letterSpacing: 3,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.lg),
          Image.asset(
            'assets/welcome_briefcase.png',
            width: 240,
            height: 150,
            fit: BoxFit.contain,
            excludeFromSemantics: true,
          ),
          const SizedBox(height: ZSpace.md),
          Text(
            Strings.of(context)['welcomeTagline'],
            textAlign: TextAlign.center,
            style: textTheme.headlineSmall?.copyWith(color: Colors.white),
          ),
        ],
      ),
    );
  }
}
