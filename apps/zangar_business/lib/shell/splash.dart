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

/// Four-petal clover mark of the ZANGAR Business splash (ref 01); the
/// top-right petal is a lighter tint.
class _CloverPainter extends CustomPainter {
  const _CloverPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final g = size.width * 0.04;
    final cw = (size.width - g) / 2, ch = (size.height - g) / 2;
    const big = Radius.circular(1000);
    final r = Radius.circular(cw * 0.12);
    RRect petal(double x, double y, bool l, bool t) => RRect.fromRectAndCorners(
      Rect.fromLTWH(x, y, cw, ch),
      topLeft: (!l && !t) ? r : big,
      topRight: (l && !t) ? r : big,
      bottomLeft: (!l && t) ? r : big,
      bottomRight: (l && t) ? r : big,
    );
    final white = Paint()..color = const Color(0xFFFBF9FE);
    canvas.drawRRect(petal(0, 0, true, true), white);
    canvas.drawRRect(
      petal(cw + g, 0, false, true),
      Paint()..color = const Color(0xFFDACDFB),
    );
    canvas.drawRRect(petal(0, ch + g, true, false), white);
    canvas.drawRRect(petal(cw + g, ch + g, false, false), white);
  }

  @override
  bool shouldRepaint(_CloverPainter old) => false;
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
                  width: 84,
                  height: 80,
                  child: CustomPaint(painter: _CloverPainter()),
                ),
                const SizedBox(height: ZSpace.sm),
                Text(
                  'ZANGAR',
                  textAlign: TextAlign.center,
                  style: textTheme.displaySmall?.copyWith(
                    color: Colors.white,
                    fontSize: 52,
                    height: 1.1,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: ZSpace.xs),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xFF5A27CC),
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
            key: const Key('splash-briefcase'),
            'assets/welcome_briefcase.png',
            width: 220,
            height: 138,
            fit: BoxFit.contain,
            excludeFromSemantics: true,
          ),
          const SizedBox(height: ZSpace.md),
          Text(
            key: const Key('splash-tagline'),
            Strings.of(context)['welcomeTagline'],
            textAlign: TextAlign.center,
            style: textTheme.titleLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }
}
