import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../home/home_tokens.dart';

/// The success illustration: a violet rounded badge with a white check and bright sparks around it.
class ZSuccessBadge extends StatelessWidget {
  const ZSuccessBadge({super.key, this.size = 380});
  final double size;

  @override
  Widget build(BuildContext context) {
    final u = context.hpx;
    return ExcludeSemantics(
      child: SizedBox(
        width: u(size),
        height: u(size * 0.82),
        child: CustomPaint(painter: _BadgePainter()),
      ),
    );
  }
}

class _BadgePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2, cy = size.height * 0.52;
    final side = size.height * 0.62;
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, cy), width: side, height: side),
      Radius.circular(side * 0.3),
    );
    // soft ground shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, cy + side * 0.62),
        width: side * 0.9,
        height: side * 0.12,
      ),
      Paint()
        ..color = const Color(0x22443AA0)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    canvas.drawRRect(
      rect.shift(Offset(0, side * 0.05)),
      Paint()
        ..color = const Color(0x553809E4)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );
    canvas.drawRRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF9B6CFF), Color(0xFF5B2BE8), Color(0xFF3F14D6)],
        ).createShader(rect.outerRect),
    );
    canvas.drawRRect(
      rect.deflate(side * 0.015),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = side * 0.02
        ..color = Colors.white24,
    );
    final check = Path()
      ..moveTo(cx - side * 0.2, cy + side * 0.0)
      ..lineTo(cx - side * 0.05, cy + side * 0.15)
      ..lineTo(cx + side * 0.22, cy - side * 0.14);
    canvas.drawPath(
      check,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = side * 0.115
        ..color = Colors.white,
    );
    final spark = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = side * 0.05;
    void dash(double angle, double r1, double r2, Color color) {
      final a = angle * math.pi / 180;
      canvas.drawLine(
        Offset(cx + math.cos(a) * r1, cy + math.sin(a) * r1),
        Offset(cx + math.cos(a) * r2, cy + math.sin(a) * r2),
        spark..color = color,
      );
    }

    const amber = Color(0xFFFFB400), violet = Color(0xFF5B3CE8);
    dash(-150, side * 0.72, side * 0.88, amber);
    dash(-118, side * 0.74, side * 0.9, violet);
    dash(-52, side * 0.74, side * 0.9, amber);
    dash(-24, side * 0.76, side * 0.92, violet);
    dash(14, side * 0.74, side * 0.9, violet);
    dash(168, side * 0.74, side * 0.9, amber);
    dash(52, side * 0.76, side * 0.9, amber);
  }

  @override
  bool shouldRepaint(_BadgePainter old) => false;
}
