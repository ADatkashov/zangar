import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// Ref 55 medallion: a pale disc with a bold green check and short rays around it.
class JobDoneMedallion extends StatelessWidget {
  const JobDoneMedallion({super.key});

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return CustomPaint(
      size: const Size(160, 140),
      painter: _DoneMedallionPainter(z.primary),
    );
  }
}

class _DoneMedallionPainter extends CustomPainter {
  const _DoneMedallionPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final rayPaint = Paint()
      ..color = color.withValues(alpha: 0.75)
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    // Upper and side ticks only, as in the mock (nothing below the disc).
    for (final deg in const [
      -165.0,
      -140.0,
      -115.0,
      -85.0,
      -55.0,
      -25.0,
      0.0,
    ]) {
      final rad = deg * math.pi / 180;
      final dir = Offset(math.cos(rad), math.sin(rad));
      canvas.drawLine(center + dir * 60, center + dir * 72, rayPaint);
    }
    canvas.drawCircle(
      center,
      52,
      Paint()..color = color.withValues(alpha: 0.18),
    );
    final check = Path()
      ..moveTo(center.dx - 26, center.dy + 4)
      ..lineTo(center.dx - 8, center.dy + 22)
      ..lineTo(center.dx + 30, center.dy - 26);
    canvas.drawPath(
      check,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 11
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_DoneMedallionPainter oldDelegate) =>
      oldDelegate.color != color;
}
