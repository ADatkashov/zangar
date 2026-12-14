import 'package:material_ui/material_ui.dart';

/// Wave backdrops of the Client auth references: [ZangarWaves.dark] is the splash (deep indigo with glowing ribbons, ref 24),
/// [ZangarWaves.light] the lavender wash behind welcome / sign-in / city / logged-out (refs 25-30, 46). Drawn, not images,
/// so it fills any screen size without stretching; [child] sits on top.
class ZangarWaves extends StatelessWidget {
  const ZangarWaves.dark({super.key, this.child}) : dark = true;
  const ZangarWaves.light({super.key, this.child}) : dark = false;

  final bool dark;
  final Widget? child;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _WavesPainter(dark: dark),
        child: child ?? const SizedBox.expand(),
      );
}

class _WavesPainter extends CustomPainter {
  const _WavesPainter({required this.dark});
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final rect = Offset.zero & size;
    if (dark) {
      canvas.drawRect(
        rect,
        Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF14085E), Color(0xFF2A0C8C), Color(0xFF160A62)], stops: [0, 0.55, 1]).createShader(rect),
      );
      // Soft violet bloom behind the mark.
      canvas.drawRect(
        rect,
        Paint()..shader = RadialGradient(center: const Alignment(0.2, -0.3), radius: 0.9, colors: const [Color(0x553D18C8), Color(0x00000000)]).createShader(rect),
      );
      void ribbon(Path path, {required Color glow, required double width, required Path area, required Offset bloom, required double bloomRadius}) {
        // Violet body of the wave on one side of the ribbon, brightest at [bloom] and fading away.
        canvas.save();
        canvas.clipPath(area);
        canvas.drawRect(rect, Paint()..shader = RadialGradient(center: Alignment((bloom.dx / w) * 2 - 1, (bloom.dy / h) * 2 - 1), radius: bloomRadius, colors: const [Color(0xAA7B2FE6), Color(0x00000000)]).createShader(rect));
        canvas.restore();
        canvas.drawPath(path, Paint()..style = PaintingStyle.stroke..strokeWidth = width * 5..color = glow.withValues(alpha: 0.22)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14));
        canvas.drawPath(path, Paint()..style = PaintingStyle.stroke..strokeWidth = width..color = glow.withValues(alpha: 0.85)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.6));
      }

      // Upper sweep from the top-left corner towards the right edge; the wave body is above it.
      final up = Path()
        ..moveTo(-w * 0.1, h * 0.10)
        ..cubicTo(w * 0.35, h * 0.14, w * 0.80, h * 0.24, w * 1.05, h * 0.40);
      ribbon(up, glow: const Color(0xFFB56BFF), width: 1.8, area: Path.from(up)..lineTo(w * 1.05, -10)..lineTo(-w * 0.1, -10)..close(), bloom: Offset(w, h * 0.18), bloomRadius: 0.9);
      // Lower-left arc; the wave body is to its left.
      final low = Path()
        ..moveTo(-w * 0.05, h * 0.58)
        ..cubicTo(w * 0.10, h * 0.78, w * 0.35, h * 0.90, w * 0.62, h * 0.99);
      ribbon(low, glow: const Color(0xFFD27BFF), width: 2.0, area: Path.from(low)..lineTo(-w * 0.05, h * 1.02)..close(), bloom: Offset(0, h * 0.86), bloomRadius: 0.8);
      // Bottom-right swell; the wave body is below it.
      final br = Path()
        ..moveTo(w * 0.25, h * 1.02)
        ..cubicTo(w * 0.55, h * 0.88, w * 0.85, h * 0.86, w * 1.05, h * 0.90);
      ribbon(br, glow: const Color(0xFF9C5CFF), width: 1.6, area: Path.from(br)..lineTo(w * 1.05, h * 1.02)..close(), bloom: Offset(w, h), bloomRadius: 0.7);
      return;
    }
    canvas.drawRect(
      rect,
      Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF1EAFF), Color(0xFFF8F5FF), Color(0xFFFBFAFE)], stops: [0, 0.4, 1]).createShader(rect),
    );
    final blob = Paint()..color = const Color(0xFFE6DCFF).withValues(alpha: 0.65);
    canvas.drawPath(
      Path()
        ..moveTo(0, 0)
        ..lineTo(w * 0.55, 0)
        ..cubicTo(w * 0.40, h * 0.07, w * 0.20, h * 0.13, 0, h * 0.30)
        ..close(),
      blob,
    );
    canvas.drawPath(
      Path()
        ..moveTo(w, h * 0.55)
        ..cubicTo(w * 0.80, h * 0.68, w * 0.45, h * 0.80, w * 0.20, h)
        ..lineTo(w, h)
        ..close(),
      Paint()..color = const Color(0xFFEFE8FF).withValues(alpha: 0.7),
    );
  }

  @override
  bool shouldRepaint(covariant _WavesPainter oldDelegate) => oldDelegate.dark != dark;
}
