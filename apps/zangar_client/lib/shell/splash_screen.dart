import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';

/// The frame's ground, also the native window behind the first Flutter frame (android colors.xml, iOS LaunchBackground).
const splashColor = Color(0xFF1B0462);
const _glow = Color(0xFF7C5CFF);
const _mark = Color(0xFFB3A2FF);
const _ink = Color(0xFFF7F3F8);
const _tagline = Color(0xFFD9D2F5);

/// V3.1 127:102718, shown while the stored session is restored: three soft circles, the mark beside the wordmark, the
/// tagline and the loading dots. No network is needed for this step, so it is brief. The mark is the app's current one:
/// the frame's new Z is a proposal the owner has not approved.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return ZIosStatusBarOnDark(
      child: Scaffold(
        backgroundColor: splashColor,
        body: CustomPaint(
          key: const Key('splash'),
          painter: const _GlowPainter(),
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // It shrinks instead of breaking on narrow screens.
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        const SizedBox(width: 44, height: 37, child: CustomPaint(painter: ZangarMarkPainter(_mark))),
                        const SizedBox(width: 12),
                        Text('ZANGAR', textScaler: TextScaler.noScaling, style: ZV31Text.headline.copyWith(color: _ink, fontSize: 34)),
                      ]),
                    ),
                    const SizedBox(height: 20),
                    Text(s['splashTagline'], textAlign: TextAlign.center, style: ZV31Text.title.copyWith(color: _tagline)),
                    const SizedBox(height: 20),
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

/// The frame's blurred circles, placed on its 390x844 canvas and scaled to the screen.
class _GlowPainter extends CustomPainter {
  const _GlowPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 390;
    for (final (x, y, r, alpha) in const [(50.0, 100.0, 190.0, 0.35), (380.0, 730.0, 210.0, 0.3), (310.0, 180.0, 60.0, 0.18)]) {
      canvas.drawCircle(
        Offset(x * k, y / 844 * size.height),
        r * k,
        Paint()
          ..color = _glow.withValues(alpha: alpha)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 45 * k),
      );
    }
  }

  @override
  bool shouldRepaint(_GlowPainter old) => false;
}
