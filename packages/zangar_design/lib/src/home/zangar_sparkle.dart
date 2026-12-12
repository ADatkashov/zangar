import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// The sparkle brand mark used on the splash and sign-in surfaces (owner-selected
/// from the login references). Drawn, not an image; the slanted-Z `ZangarLogo`
/// remains the in-app header mark until the brand is unified.
class ZangarSparkleMark extends StatelessWidget {
  const ZangarSparkleMark({super.key, this.size = 48});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'ZANGAR',
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: const _SparklePainter()),
      ),
    );
  }
}

class _SparklePainter extends CustomPainter {
  const _SparklePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final center = Offset(s / 2, s / 2);
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: const [Color(0xFFB388FF), Color(0xFF7C4DFF), Color(0xFF4F46E5)],
      ).createShader(Offset.zero & size)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-0.35);
    for (var i = 0; i < 4; i++) {
      canvas.save();
      canvas.rotate(i * math.pi / 2);
      final petal = Rect.fromCenter(
        center: Offset(0, -s * 0.27),
        width: s * 0.34,
        height: s * 0.56,
      );
      canvas.drawOval(petal, paint);
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
