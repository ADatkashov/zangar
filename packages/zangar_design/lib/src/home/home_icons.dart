
import 'package:material_ui/material_ui.dart';

import 'home_tokens.dart';

class ZHomeFilterIconPainter extends CustomPainter {
  const ZHomeFilterIconPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 40, size.height / 40);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.3
      ..strokeCap = StrokeCap.round;
    for (final knob in [const Offset(15, 13), const Offset(25, 27)]) {
      canvas.drawLine(Offset(6, knob.dy), Offset(knob.dx - 4, knob.dy), stroke);
      canvas.drawLine(Offset(knob.dx + 4, knob.dy), Offset(34, knob.dy), stroke);
      canvas.drawCircle(knob, 4, stroke);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(ZHomeFilterIconPainter old) => old.color != color;
}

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
      ..strokeWidth = 3.6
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
        canvas.drawLine(const Offset(23, 8), const Offset(39, 8), line);
        canvas.drawLine(const Offset(31, 8), const Offset(31, 20), line);
        canvas.drawPath(
          Path()
            ..moveTo(13, 24)
            ..lineTo(21, 24)
            ..lineTo(23, 19)
            ..lineTo(40, 19)
            ..lineTo(43, 24)
            ..quadraticBezierTo(54, 24, 55, 36)
            ..lineTo(55, 43)
            ..lineTo(45, 43)
            ..lineTo(45, 37)
            ..lineTo(13, 37)
            ..lineTo(13, 40)
            ..lineTo(6, 40)
            ..lineTo(6, 22)
            ..lineTo(13, 22)
            ..close(),
          line,
        );
        canvas.drawPath(
          Path()
            ..moveTo(50, 49)
            ..quadraticBezierTo(45, 55, 45, 58)
            ..quadraticBezierTo(45, 62, 50, 62)
            ..quadraticBezierTo(55, 62, 55, 58)
            ..quadraticBezierTo(55, 55, 50, 49),
          line,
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
        canvas.drawPath(
          Path()
            ..moveTo(13, 28)
            ..lineTo(13, 17)
            ..quadraticBezierTo(13, 12, 18, 12)
            ..lineTo(46, 12)
            ..quadraticBezierTo(51, 12, 51, 17)
            ..lineTo(51, 28),
          line,
        );
        canvas.drawPath(
          Path()
            ..moveTo(7, 49)
            ..lineTo(7, 32)
            ..quadraticBezierTo(7, 26, 13, 26)
            ..quadraticBezierTo(19, 26, 19, 32)
            ..lineTo(19, 39)
            ..lineTo(45, 39)
            ..lineTo(45, 32)
            ..quadraticBezierTo(45, 26, 51, 26)
            ..quadraticBezierTo(57, 26, 57, 32)
            ..lineTo(57, 49)
            ..close(),
          line,
        );
        canvas.drawLine(const Offset(32, 12), const Offset(32, 39), line);
        canvas.drawLine(const Offset(13, 49), const Offset(13, 55), line);
        canvas.drawLine(const Offset(51, 49), const Offset(51, 55), line);
      case 'handyman': // drill
        canvas.drawPath(
          Path()
            ..moveTo(21, 13)
            ..lineTo(45, 13)
            ..quadraticBezierTo(55, 14, 60, 22)
            ..lineTo(60, 26)
            ..quadraticBezierTo(55, 34, 45, 35)
            ..lineTo(39, 35)
            ..lineTo(31, 57)
            ..lineTo(20, 57)
            ..lineTo(24, 34)
            ..lineTo(21, 31)
            ..close(),
          line,
        );
        canvas.drawLine(const Offset(7, 19), const Offset(21, 19), line);
        canvas.drawLine(const Offset(4, 28), const Offset(21, 28), line);
        canvas.drawLine(const Offset(44, 20), const Offset(51, 20), line);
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

