import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/biz_wordmark.dart';
import '../ui/strings.dart';

/// Shown while the stored session is restored (V3.1 127:140444): the wordmark, the tagline and three dots that are
/// the loading indicator itself. No network is needed for this step.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    const lavender = Color(0xFFD9CEFF);
    return Scaffold(
      key: const Key('splash'),
      backgroundColor: const Color(0xFF1E0562),
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: CustomPaint(
          painter: const _BackdropPainter(),
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const BizWordmark(
                      key: Key('splash-mark'),
                      markHeight: 30,
                      color: Colors.white,
                      mark: Color(0xFFB7A1FF),
                      badge: Color(0xFFB7A1FF),
                      badgeText: Color(0xFF1B0462),
                    ),
                    const SizedBox(height: 28),
                    Text(
                      s['welcomeTagline'],
                      key: const Key('splash-tagline'),
                      textAlign: TextAlign.center,
                      style: ZV31Text.title.copyWith(color: lavender),
                    ),
                    const SizedBox(height: 28),
                    ZangarLoadingDots(semanticLabel: s['splashLoading']),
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

/// The frame's backdrop: deep indigo with a few soft violet blooms.
class _BackdropPainter extends CustomPainter {
  const _BackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = const Color(0xFF1E0562));
    void bloom(double x, double y, double r, Color color) {
      final circle = Rect.fromCircle(center: Offset(size.width * x, size.height * y), radius: size.height * r);
      canvas.drawRect(rect, Paint()..shader = RadialGradient(colors: [color, color, color.withValues(alpha: 0)], stops: const [0, 0.45, 1]).createShader(circle));
    }

    bloom(0.08, 0.06, 0.26, const Color(0x99452A9C));
    bloom(1.02, 0.86, 0.30, const Color(0x994A2AA6));
    bloom(1.0, 0.04, 0.24, const Color(0x80140340));
  }

  @override
  bool shouldRepaint(_BackdropPainter old) => false;
}
