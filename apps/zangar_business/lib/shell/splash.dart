import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/biz_chrome.dart';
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
                  ? const [
                      Color(0xFF201044),
                      Color(0xFF39177D),
                      Color(0xFF6238A3),
                    ]
                  : const [
                      Color(0xFF3A0FA0),
                      Color(0xFF6A34EA),
                      Color(0xFFC29DFC),
                    ],
            ),
          ),
          child: CustomPaint(
            key: const Key('splash-waves'),
            painter: _SplashWavesPainter(dark: dark),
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
                        tween: Tween(
                          begin: reduceMotion ? 1.0 : 0.85,
                          end: 1.0,
                        ),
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
      ),
    );
  }
}

/// Soft translucent wave bands behind the content (ref 01).
class _SplashWavesPainter extends CustomPainter {
  const _SplashWavesPainter({required this.dark});
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final a = dark ? 0.5 : 1.0;
    // Dark lobe on the left-centre.
    final dk = Path()
      ..moveTo(0, h * 0.37)
      ..cubicTo(w * 0.35, h * 0.38, w * 0.55, h * 0.22, w, h * 0.2)
      ..lineTo(w, h * 0.62)
      ..cubicTo(w * 0.7, h * 0.48, w * 0.2, h * 0.5, 0, h * 0.7)
      ..close();
    canvas.drawPath(
      dk,
      Paint()..color = const Color(0xFF2A0C8C).withValues(alpha: 0.30 * a),
    );
    // Bright upper-right band.
    final up = Path()
      ..moveTo(w * 0.45, 0)
      ..cubicTo(w * 0.7, h * 0.14, w * 0.9, h * 0.1, w, h * 0.07)
      ..lineTo(w, 0)
      ..close();
    canvas.drawPath(
      up,
      Paint()..color = Colors.white.withValues(alpha: 0.10 * a),
    );
    // Light lower sweep.
    final lo = Path()
      ..moveTo(0, h * 0.62)
      ..cubicTo(w * 0.35, h * 0.72, w * 0.55, h * 0.95, w * 0.8, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      lo,
      Paint()..color = Colors.white.withValues(alpha: 0.10 * a),
    );
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = Colors.white.withValues(alpha: 0.14 * a);
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.42, h * 0.38)
        ..cubicTo(w * 0.7, h * 0.3, w * 0.85, h * 0.2, w, h * 0.21),
      edge,
    );
  }

  @override
  bool shouldRepaint(_SplashWavesPainter old) => old.dark != dark;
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
                  key: Key('splash-mark'),
                  width: 110,
                  height: 104,
                  child: CustomPaint(painter: BizCloverPainter()),
                ),
                const SizedBox(height: ZSpace.sm),
                Text(
                  'ZANGAR',
                  textAlign: TextAlign.center,
                  style: textTheme.displaySmall?.copyWith(
                    color: Colors.white,
                    fontSize: 66,
                    height: 1.1,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: ZSpace.xs),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xFF7A4BEA),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: ZSpace.xs + 2,
                      horizontal: ZSpace.xl,
                    ),
                    child: Text(
                      'BUSINESS',
                      textAlign: TextAlign.center,
                      style: textTheme.labelLarge?.copyWith(
                        color: Colors.white,
                        letterSpacing: 5,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.lg),
          Image.asset(
            key: const Key('splash-briefcase'),
            'assets/welcome_briefcase.png',
            width: 280,
            height: 176,
            fit: BoxFit.contain,
            excludeFromSemantics: true,
          ),
          const SizedBox(height: ZSpace.md),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 330),
            child: Text(
              key: const Key('splash-tagline'),
              Strings.of(context)['welcomeTagline'],
              textAlign: TextAlign.center,
              style: textTheme.titleLarge?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w400,
                fontSize: 25,
              ),
            ),
          ),
          // Ref 01: the dots sit well below the tagline.
          const SizedBox(height: ZSpace.xl + ZSpace.lg),
          // Reference dots: decorative loading indicator, not a control.
          ExcludeSemantics(
            child: Row(
              key: const Key('splash-dots'),
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < 3; i++)
                  Container(
                    width: 8,
                    height: 8,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: i == 0 ? 1 : 0.45),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
