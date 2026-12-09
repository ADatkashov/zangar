import 'package:material_ui/material_ui.dart';

import 'home_tokens.dart';

/// The ZANGAR mark (a slanted "Z" of two bars joined by a diagonal) with the wordmark. Drawn, not an image.
class ZangarLogo extends StatelessWidget {
  const ZangarLogo({super.key, this.height = 48, this.showWordmark = true});
  final double height;
  final bool showWordmark;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final mark = SizedBox(width: height * 1.18, height: height, child: CustomPaint(painter: ZangarMarkPainter(c.accent)));
    if (!showWordmark) return Semantics(label: 'ZANGAR', child: mark);
    return Semantics(
      label: 'ZANGAR',
      excludeSemantics: true,
      child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.center, children: [
        mark,
        SizedBox(width: height * 0.24),
        Text(
          'ZANGAR',
          textScaler: TextScaler.noScaling,
          style: zHomeText(size: height * 1.04, height: 1, weight: FontWeight.w800, letterSpacing: 0, color: c.logoText),
        ),
      ]),
    );
  }
}

class ZangarMarkPainter extends CustomPainter {
  const ZangarMarkPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    Path poly(List<List<double>> pts) {
      final path = Path()..moveTo(pts.first[0] * w, pts.first[1] * h);
      for (final q in pts.skip(1)) {
        path.lineTo(q[0] * w, q[1] * h);
      }
      return path..close();
    }

    // Upper bar and lower bar are skewed parallelograms; the diagonal joins the right end of the top bar to the left end of the bottom bar.
    final top = poly([[0.22, 0.02], [0.99, 0.02], [0.88, 0.40], [0.34, 0.40]]);
    final diagonal = poly([[0.78, 0.36], [0.98, 0.36], [0.30, 0.66], [0.10, 0.66]]);
    final bottom = poly([[0.20, 0.60], [0.74, 0.60], [0.63, 0.98], [0.01, 0.98]]);
    final shader = LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [color.withValues(alpha: 0.86), color, Color.lerp(color, const Color(0xFF1B1470), 0.35)!])
        .createShader(Offset.zero & size);
    final paint = Paint()
      ..shader = shader
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    final round = Paint()
      ..shader = shader
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = h * 0.07;
    for (final path in [top, diagonal, bottom]) {
      canvas.drawPath(path, paint);
      canvas.drawPath(path, round);
    }
  }

  @override
  bool shouldRepaint(ZangarMarkPainter old) => old.color != color;
}
