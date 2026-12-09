import 'package:material_ui/material_ui.dart';

import 'home_tokens.dart';

/// The ZANGAR mark (two rounded, slanted strokes) with the wordmark. Drawn, not an image.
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
    canvas.save();
    canvas.scale(size.width / 44, size.height / 38);
    final upper = Path()
      ..moveTo(9, 1)
      ..lineTo(36, 1)
      ..cubicTo(43, 1, 46, 5, 42, 11)
      ..quadraticBezierTo(40, 17, 34, 17)
      ..lineTo(8, 17)
      ..cubicTo(-2, 17, -1, 1, 9, 1)
      ..close();
    final lower = Path()
      ..moveTo(18, 19)
      ..lineTo(33, 19)
      ..quadraticBezierTo(36, 19, 33, 23)
      ..lineTo(22, 35)
      ..quadraticBezierTo(20, 38, 15, 38)
      ..lineTo(8, 38)
      ..quadraticBezierTo(0, 38, 5, 32)
      ..lineTo(14, 22)
      ..quadraticBezierTo(16, 19, 18, 19)
      ..close();
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [color, Color.lerp(color, const Color(0xFF1B1470), 0.25)!],
      ).createShader(const Rect.fromLTWH(0, 0, 44, 38));
    canvas.drawPath(upper, paint);
    canvas.drawPath(lower, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(ZangarMarkPainter old) => old.color != color;
}
