import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Backdrop of the Client splash (reference 24): near-black indigo with violet blooms and four glowing
/// ribbon rims (top-left sweep, right swell, lower-left arc, bottom-right swell). Drawn, not an image, so
/// it fills every screen size without stretching. Separate from `ZangarWaves.dark`, which the dark
/// sign-in / welcome screens keep using. [child] sits on top.
class ZangarSplashBackdrop extends StatelessWidget {
  const ZangarSplashBackdrop({super.key, this.child});
  final Widget? child;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: const _SplashPainter(),
        child: child ?? const SizedBox.expand(),
      );
}

class _SplashPainter extends CustomPainter {
  const _SplashPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final rect = Offset.zero & size;
    Offset at(double fx, double fy) => Offset(w * fx, h * fy);

    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1E0360), Color(0xFF1B0462), Color(0xFF1F036A), Color(0xFF2A067A), Color(0xFF180458)],
          stops: [0, 0.3, 0.5, 0.72, 1],
        ).createShader(rect),
    );

    void bloom(Offset c, double radius, Color color) {
      final circle = Rect.fromCircle(center: c, radius: radius);
      canvas.drawRect(rect, Paint()..shader = RadialGradient(colors: [color, color.withValues(alpha: 0)]).createShader(circle));
    }

    // Dark pockets between the ribbons, then the violet bodies of the waves.
    bloom(at(0.95, 0.02), h * 0.34, const Color(0xE60A0138));
    bloom(at(0.0, 0.31), h * 0.22, const Color(0xCC0E0248));
    bloom(at(0.0, 0.0), h * 0.36, const Color(0xCC4A10A4));
    bloom(at(1.0, 0.37), h * 0.30, const Color(0xCC5A15A0));
    bloom(at(0.0, 0.63), h * 0.27, const Color(0xEEB048F2));
    bloom(at(1.0, 0.82), h * 0.24, const Color(0x776A27C2));
    bloom(at(0.45, 0.93), h * 0.17, const Color(0xAA3A0E96));

    void rim(Path path, {required Offset from, required Offset to, required Color core, required Color glow, double width = 2.6}) {
      final fade = LinearGradient(colors: [core.withValues(alpha: 0.7), core.withValues(alpha: 0.05)]).createShader(Rect.fromPoints(from, to));
      canvas.drawPath(path, Paint()..style = PaintingStyle.stroke..strokeWidth = width * 16..color = glow.withValues(alpha: 0.36)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22));
      canvas.drawPath(path, Paint()..style = PaintingStyle.stroke..strokeWidth = width * 5..color = glow.withValues(alpha: 0.5)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7));
      canvas.drawPath(path, Paint()..style = PaintingStyle.stroke..strokeWidth = width..shader = fade..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.6));
    }

    final a = Path()
      ..moveTo(w * -0.03, h * 0.062)
      ..cubicTo(w * 0.20, h * 0.15, w * 0.30, h * 0.30, w * 0.62, h * 0.36);
    rim(a, from: at(0, 0.06), to: at(0.62, 0.36), core: const Color(0xFFC08CFF), glow: const Color(0xFF8E3BFF));

    final b = Path()
      ..moveTo(w * 1.03, h * 0.355)
      ..cubicTo(w * 0.92, h * 0.43, w * 0.80, h * 0.47, w * 0.52, h * 0.50);
    rim(b, from: at(1.0, 0.36), to: at(0.52, 0.50), core: const Color(0xFFB07BFF), glow: const Color(0xFF7B2FF0), width: 2.2);

    final c = Path()
      ..moveTo(w * -0.03, h * 0.565)
      ..cubicTo(w * 0.06, h * 0.66, w * 0.20, h * 0.76, w * 0.55, h * 0.82);
    rim(c, from: at(0, 0.58), to: at(0.55, 0.82), core: const Color(0xFFE2A2FF), glow: const Color(0xFFC25BFF), width: 3);

    final d = Path()
      ..moveTo(w * 0.30, h * 0.93)
      ..cubicTo(w * 0.45, h * 0.86, w * 0.75, h * 0.80, w * 1.03, h * 0.80);
    rim(d, from: at(1.0, 0.80), to: at(0.25, 0.95), core: const Color(0xFFB98BFF), glow: const Color(0xFF8B4DF5), width: 2.4);
  }

  @override
  bool shouldRepaint(covariant _SplashPainter oldDelegate) => false;
}

/// Three-dot loading indicator of the splash (reference 24 shows three dots with the middle one lit). It is
/// the real loading state: the lit dot travels while the stored session is restored. With reduced motion
/// the middle dot stays lit and nothing animates.
class ZangarLoadingDots extends StatefulWidget {
  const ZangarLoadingDots({super.key, this.semanticLabel});
  final String? semanticLabel;

  @override
  State<ZangarLoadingDots> createState() => _ZangarLoadingDotsState();
}

class _ZangarLoadingDotsState extends State<ZangarLoadingDots> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));
  bool _still = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (_still) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: widget.semanticLabel,
      liveRegion: false,
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            // Position of the lit dot along 0..2; reduced motion pins it to the middle one.
            final lit = _still ? 1.0 : (_c.value < 0.5 ? _c.value * 4 : 2 - (_c.value - 0.5) * 4);
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < 3; i++) ...[
                  if (i > 0) const SizedBox(width: 9.5),
                  _dot(math.max(0.0, 1 - (lit - i).abs())),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _dot(double t) => Container(
        width: 7,
        height: 7,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Color.lerp(const Color(0xFF7A55D6).withValues(alpha: 0.65), const Color(0xFFE6D9FF), t),
        ),
      );
}
