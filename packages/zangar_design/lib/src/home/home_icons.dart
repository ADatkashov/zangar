
import 'package:material_ui/material_ui.dart';

import 'home_tokens.dart';

/// Contour icons of the Home categories, drawn (no icon font): the server sends only a stable key such as `plumbing`.
/// Unknown keys fall back to the generic "other" icon, never to an empty space.
class ZCategoryIcon extends StatelessWidget {
  const ZCategoryIcon({super.key, required this.iconKey, this.size = 32, this.color});
  final String? iconKey;
  final double size;
  final Color? color;

  static const known = {'plumbing', 'electrical', 'repair', 'cleaning', 'furniture', 'handyman', 'climate', 'other'};

  @override
  Widget build(BuildContext context) {
    final c = color ?? ZHomeColors.of(context).icon;
    return SizedBox(width: size, height: size, child: CustomPaint(painter: ZCategoryIconPainter(known.contains(iconKey) ? iconKey! : 'other', c)));
  }
}

class ZCategoryIconPainter extends CustomPainter {
  const ZCategoryIconPainter(this.iconKey, this.color);
  final String iconKey;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 64, size.height / 64); // all shapes are drawn on a 64 x 64 grid
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    final fill = Paint()..color = color;
    RRect rr(double l, double t, double w, double h, double r) => RRect.fromRectAndRadius(Rect.fromLTWH(l, t, w, h), Radius.circular(r));
    Path star(double x, double y, double r) => Path()
      ..moveTo(x, y - r)
      ..quadraticBezierTo(x, y, x + r, y)
      ..quadraticBezierTo(x, y, x, y + r)
      ..quadraticBezierTo(x, y, x - r, y)
      ..quadraticBezierTo(x, y, x, y - r);

    switch (iconKey) {
      case 'plumbing': // tap with a drop
        canvas.drawLine(const Offset(24, 8), const Offset(40, 8), line);
        canvas.drawLine(const Offset(32, 8), const Offset(32, 18), line);
        canvas.drawPath(
          Path()
            ..moveTo(14, 30)
            ..lineTo(10, 30)
            ..quadraticBezierTo(6, 30, 6, 26)
            ..lineTo(6, 24)
            ..quadraticBezierTo(6, 20, 10, 20)
            ..lineTo(42, 20)
            ..quadraticBezierTo(50, 20, 50, 28)
            ..lineTo(50, 36)
            ..lineTo(41, 36)
            ..lineTo(41, 30)
            ..lineTo(14, 30),
          line,
        );
        canvas.drawPath(
          Path()
            ..moveTo(45.5, 43)
            ..cubicTo(41, 49, 40, 51, 40, 54)
            ..cubicTo(40, 57.5, 42.5, 59.5, 45.5, 59.5)
            ..cubicTo(48.5, 59.5, 51, 57.5, 51, 54)
            ..cubicTo(51, 51, 50, 49, 45.5, 43),
          fill,
        );
      case 'electrical': // bolt
        canvas.drawPath(
          Path()
            ..moveTo(39, 5)
            ..lineTo(14, 36)
            ..lineTo(30, 36)
            ..lineTo(24, 59)
            ..lineTo(50, 26)
            ..lineTo(34, 26)
            ..close(),
          line,
        );
      case 'repair': // paint roller
        canvas.drawRRect(rr(8, 7, 40, 16, 6), line);
        canvas.drawPath(
          Path()
            ..moveTo(48, 15)
            ..lineTo(55, 15)
            ..lineTo(55, 32)
            ..lineTo(32, 32)
            ..lineTo(32, 38),
          line,
        );
        canvas.drawRRect(rr(26, 38, 12, 20, 4), line);
      case 'cleaning': // broom with sparkles
        canvas.drawLine(const Offset(40, 6), const Offset(29, 26), line);
        canvas.drawPath(
          Path()
            ..moveTo(18, 31)
            ..lineTo(34, 25)
            ..lineTo(44, 38)
            ..lineTo(36, 51)
            ..quadraticBezierTo(22, 58, 8, 56)
            ..quadraticBezierTo(10, 42, 18, 31)
            ..close(),
          line,
        );
        canvas.drawLine(const Offset(22, 43), const Offset(30, 50), line);
        canvas.drawPath(star(52, 22, 6), fill);
        canvas.drawPath(star(54, 40, 5), fill);
      case 'furniture': // sofa
        canvas.drawRRect(rr(14, 12, 36, 22, 9), line);
        canvas.drawRRect(rr(5, 26, 14, 22, 7), line);
        canvas.drawRRect(rr(45, 26, 14, 22, 7), line);
        canvas.drawRRect(rr(14, 34, 36, 14, 4), line);
        canvas.drawLine(const Offset(14, 48), const Offset(14, 55), line);
        canvas.drawLine(const Offset(50, 48), const Offset(50, 55), line);
      case 'handyman': // drill
        canvas.drawPath(
          Path()
            ..moveTo(6, 16)
            ..lineTo(34, 16)
            ..quadraticBezierTo(44, 16, 46, 24)
            ..lineTo(58, 24)
            ..lineTo(58, 34)
            ..lineTo(46, 34)
            ..quadraticBezierTo(44, 40, 36, 40)
            ..lineTo(6, 40)
            ..close(),
          line,
        );
        canvas.drawPath(
          Path()
            ..moveTo(22, 40)
            ..lineTo(18, 57)
            ..lineTo(30, 57)
            ..lineTo(34, 40),
          line,
        );
        canvas.drawLine(const Offset(6, 24), const Offset(16, 24), line);
      case 'climate': // split air conditioner
        canvas.drawRRect(rr(5, 12, 54, 24, 7), line);
        canvas.drawLine(const Offset(13, 29), const Offset(51, 29), line);
        for (final x in [18.0, 32.0, 46.0]) {
          canvas.drawCircle(Offset(x, 48), 2.2, fill);
        }
      default: // other: 2 x 2 rounded squares
        for (final o in [const Offset(6, 6), const Offset(36, 6), const Offset(6, 36), const Offset(36, 36)]) {
          canvas.drawRRect(rr(o.dx, o.dy, 22, 22, 6), line);
        }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(ZCategoryIconPainter old) => old.iconKey != iconKey || old.color != color;
}

