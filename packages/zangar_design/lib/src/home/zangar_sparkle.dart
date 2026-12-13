import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// The sparkle brand mark used on the splash and sign-in surfaces (owner-selected
/// from the login references). Drawn, not an image; the slanted-Z `ZangarLogo`
/// remains the in-app header mark until the brand is unified.
///
/// [colors] overrides the default violet gradient so per-app headers can carry the
/// mark in their reference color (white on the Business violet hero, emerald in Pro).
class ZangarSparkleMark extends StatelessWidget {
  const ZangarSparkleMark({super.key, this.size = 48, this.colors});

  final double size;

  /// Petal gradient stops; null keeps the default violet brand gradient.
  final List<Color>? colors;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'ZANGAR',
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: _SparklePainter(colors)),
      ),
    );
  }
}

class _SparklePainter extends CustomPainter {
  const _SparklePainter([this.colors]);

  final List<Color>? colors;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final center = Offset(s / 2, s / 2);
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: colors ?? const [Color(0xFFB388FF), Color(0xFF7C4DFF), Color(0xFF4F46E5)],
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
  bool shouldRepaint(covariant _SparklePainter oldDelegate) => oldDelegate.colors != colors;
}
