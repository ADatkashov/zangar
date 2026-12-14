import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// The ZANGAR brand mark of the Client references (splash, welcome, sign-in): a four-pointed gem made of two glossy
/// crescent petals (upper-left and lower-right) separated by a dark diagonal gap. Drawn, not an image, so it stays
/// sharp and tints with the surface. [size] is the width and height of the square the mark is drawn in.
///
/// Distinct from [ZangarSparkleMark], which the other apps keep; this one is used by the Client only.
class ZangarGemMark extends StatelessWidget {
  const ZangarGemMark({super.key, this.size = 96});
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'ZANGAR',
        image: true,
        child: SizedBox.square(dimension: size, child: CustomPaint(painter: const _GemPainter())),
      );
}

class _GemPainter extends CustomPainter {
  const _GemPainter();

  /// Upper-left crescent, traced from the reference mark in a 600 x 600 box and scaled to [s].
  /// Returns the whole outline; [inner] receives just the concave inner edge (for the glossy rim).
  static Path _petal(double s, {Path? inner}) {
    final k = s / 600;
    double v(double n) => n * k;
    final path = Path()
      ..moveTo(v(358), v(190))
      ..cubicTo(v(360), v(130), v(340), v(85), v(298), v(85)) // right side and rounded top tip
      ..cubicTo(v(262), v(85), v(245), v(115), v(238), v(150)) // top lobe, left side
      ..cubicTo(v(225), v(200), v(150), v(225), v(105), v(250)) // outer edge sweeping to the left
      ..cubicTo(v(80), v(262), v(72), v(300), v(90), v(330)) // rounded left tip
      ..cubicTo(v(100), v(350), v(105), v(352), v(115), v(352))
      ..cubicTo(v(200), v(362), v(335), v(300), v(358), v(190)) // concave inner edge back up
      ..close();
    inner
      ?..moveTo(v(115), v(352))
      ..cubicTo(v(200), v(362), v(335), v(300), v(358), v(190));
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final innerA = Path();
    final petal = _petal(s, inner: innerA);
    final c = Offset(s / 2, s / 2);
    // Lower-right petal = the upper-left one turned half a circle about the centre.
    final turn = (Matrix4.identity()
          ..translateByDouble(c.dx, c.dy, 0, 1)
          ..rotateZ(math.pi)
          ..translateByDouble(-c.dx, -c.dy, 0, 1))
        .storage;
    final other = petal.transform(turn);
    final innerB = innerA.transform(turn);

    final fillA = Paint()
      ..isAntiAlias = true
      ..shader = LinearGradient(begin: Alignment(0.05, -0.85), end: Alignment(-0.7, 0.55), colors: const [Color(0xFFFF95F2), Color(0xFFB36BFF), Color(0xFF7459FF)], stops: const [0, 0.55, 1]).createShader(Offset.zero & size);
    final fillB = Paint()
      ..isAntiAlias = true
      ..shader = LinearGradient(begin: Alignment(0.85, -0.1), end: Alignment(0.05, 0.85), colors: const [Color(0xFFFF95F2), Color(0xFFB36BFF), Color(0xFF5B5EFF)], stops: const [0, 0.5, 1]).createShader(Offset.zero & size);
    // The tube between the petals: deep indigo in the middle, violet glow at the edges.
    final k = s / 600;
    final gap = Path()
      ..moveTo(115 * k, 352 * k)
      ..cubicTo(200 * k, 362 * k, 335 * k, 300 * k, 358 * k, 190 * k)
      ..quadraticBezierTo(420 * k, 232 * k, 485 * k, 248 * k)
      ..cubicTo(400 * k, 238 * k, 265 * k, 300 * k, 242 * k, 410 * k)
      ..quadraticBezierTo(180 * k, 385 * k, 115 * k, 352 * k)
      ..close();
    canvas.drawPath(
      gap,
      Paint()
        ..isAntiAlias = true
        ..shader = RadialGradient(colors: const [Color(0xFF220B8C), Color(0xFF5A22D8), Color(0xFF8A3DF0)], stops: const [0, 0.65, 1]).createShader(Rect.fromCircle(center: c, radius: s * 0.36)),
    );
    canvas.drawPath(petal, fillA);
    canvas.drawPath(other, fillB);
    // Soft sheen on the upper lobes.
    final sheen = Paint()
      ..isAntiAlias = true
      ..shader = RadialGradient(colors: const [Color(0x40FFFFFF), Color(0x00FFFFFF)]).createShader(Rect.fromCircle(center: Offset(s * 0.5, s * 0.2), radius: s * 0.2));
    canvas.drawPath(petal, sheen);
    // Glossy rim along the concave edge of each petal.
    final rim = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = s * 0.014
      ..color = const Color(0x66FFFFFF);
    canvas.drawPath(innerA, rim);
    canvas.drawPath(innerB, rim);
  }

  @override
  bool shouldRepaint(covariant _GemPainter oldDelegate) => false;
}
