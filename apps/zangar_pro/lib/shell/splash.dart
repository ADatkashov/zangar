import 'dart:ui' show ImageFilter;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart' show ZV31Text, ZangarMarkPainter;

import '../ui/strings.dart';

/// Restoring-session screen (V3.1 frame 127:203712): the violet ground with its soft glows, the «ZANGAR PRO» lockup,
/// the app's line and three loading dots. The same in both themes, as the frame has one variant.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  // Literal values of the frame; the ground and the subtitle have no token.
  static const _ground = Color(0xFF1B0462);
  static const _ink = Color(0xFFF4F3F7);
  static const _line = Color(0xFFD9D2F5);
  static const _pill = Color(0xFFB3A2FF);
  static const _onPill = Color(0xFF1C1250);

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    // White status bar icons on the violet ground, as in the frame.
    value: SystemUiOverlayStyle.light,
    child: Scaffold(
      key: const Key('splash'),
      backgroundColor: _ground,
      body: CustomPaint(
        painter: const _GlowPainter(),
        child: SizedBox.expand(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Center(
              // A short screen with large text shrinks the block instead of overflowing.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: (MediaQuery.sizeOf(context).width - 64).clamp(0, 420)),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const FittedBox(fit: BoxFit.scaleDown, child: _Lockup()),
                      const SizedBox(height: 24),
                      // Large already: it grows less, so no word breaks apart on a narrow phone.
                      MediaQuery.withClampedTextScaling(
                        maxScaleFactor: 1.3,
                        child: Text(
                          Strings.of(context)['splashSubtitle'],
                          textAlign: TextAlign.center,
                          style: ZV31Text.title.copyWith(color: _line),
                        ),
                      ),
                      const SizedBox(height: 24),
                      const _LoadingDots(),
                    ],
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

class _Lockup extends StatelessWidget {
  const _Lockup();

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'ZANGAR PRO',
    child: ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(width: 42, height: 36, child: CustomPaint(painter: ZangarMarkPainter(SplashScreen._pill))),
          const SizedBox(width: 11),
          Text(
            'ZANGAR',
            textScaler: TextScaler.noScaling,
            style: ZV31Text.headline.copyWith(
              fontSize: 32,
              height: 1.2,
              fontWeight: FontWeight.w800,
              letterSpacing: .64,
              color: SplashScreen._ink,
            ),
          ),
          const SizedBox(width: 11),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 1.5),
            decoration: const ShapeDecoration(color: SplashScreen._pill, shape: StadiumBorder()),
            child: Text(
              'PRO',
              textScaler: TextScaler.noScaling,
              style: ZV31Text.headline.copyWith(
                fontSize: 19,
                height: 1.2,
                fontWeight: FontWeight.w800,
                letterSpacing: 0,
                color: SplashScreen._onPill,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Three dots whose brightness moves along, so a slow session restore does not look frozen. With animations turned
/// off they stay as the frame draws them.
class _LoadingDots extends StatefulWidget {
  const _LoadingDots();

  @override
  State<_LoadingDots> createState() => _LoadingDotsState();
}

class _LoadingDotsState extends State<_LoadingDots> with SingleTickerProviderStateMixin {
  static const _opacity = [1.0, .6, .3];
  late final AnimationController _turn = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _turn.reset();
    } else if (!_turn.isAnimating) {
      _turn.repeat();
    }
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    key: const Key('splash-loading'),
    label: Strings.of(context)['splashLoading'],
    child: AnimatedBuilder(
      animation: _turn,
      builder: (context, _) {
        final lit = (_turn.value * 3).floor() % 3;
        return Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 10,
          children: [
            for (var i = 0; i < 3; i++)
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: _opacity[(i - lit) % 3]),
                  shape: BoxShape.circle,
                ),
              ),
          ],
        );
      },
    ),
  );
}

/// The three blurred circles of the frame, placed on its 390x844 canvas and stretched with the screen.
class _GlowPainter extends CustomPainter {
  const _GlowPainter();

  static const _glow = Color(0xFF7C5CFF);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final sx = size.width / 390, sy = size.height / 844;
    for (final (x, y, r, alpha) in const [
      (50.0, 100.0, 190.0, .35),
      (380.0, 730.0, 210.0, .30),
      (310.0, 180.0, 60.0, .18),
    ]) {
      canvas.drawCircle(
        Offset(x * sx, y * sy),
        r * sx.clamp(0, 1.6),
        Paint()
          ..color = _glow.withValues(alpha: alpha)
          ..imageFilter = ImageFilter.blur(sigmaX: 45, sigmaY: 45, tileMode: TileMode.decal),
      );
    }
  }

  @override
  bool shouldRepaint(_GlowPainter old) => false;
}
