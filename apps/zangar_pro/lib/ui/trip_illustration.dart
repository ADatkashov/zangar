import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// Refs 28/30: the van-and-route hero above the order card, drawn in code on
/// design-system colors (no raster/licensed asset). [arrival] mirrors the scene:
/// the van drives in from the right towards a flag pin with a dotted route.
class TripIllustration extends StatelessWidget {
  const TripIllustration({super.key, required this.arrival});
  final bool arrival;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      excludeSemantics: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: CustomPaint(
          key: Key(arrival ? 'trip-illustration-arrive' : 'trip-illustration-depart'),
          size: const Size(double.infinity, 150),
          painter: _TripPainter(primary: z.primary, arrival: arrival, dark: dark),
        ),
      ),
    );
  }
}

class _TripPainter extends CustomPainter {
  _TripPainter({required this.primary, required this.arrival, required this.dark});
  final Color primary;
  final bool arrival;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    _sky(canvas, size);
    _skyline(canvas, w, h);
    _hills(canvas, w, h);
    final vanW = math.min(w * 0.4, 150.0);
    final vanX = arrival ? w - vanW - w * 0.06 : w * 0.06;
    final vanBase = h - 10;
    final pin = Offset(arrival ? w * 0.2 : w * 0.8, h * 0.3);
    _route(canvas, w, h, vanX, vanW, vanBase, pin);
    _pin(canvas, pin);
    _van(canvas, Offset(vanX, vanBase), vanW);
  }

  void _sky(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [primary.withValues(alpha: 0.05), primary.withValues(alpha: 0.18)],
        ).createShader(Offset.zero & size),
    );
  }

  void _skyline(Canvas canvas, double w, double h) {
    final fill = Paint()..color = primary.withValues(alpha: dark ? 0.28 : 0.16);
    final win = Paint()..color = Colors.white.withValues(alpha: dark ? 0.18 : 0.55);
    const blocks = [(0.30, 0.34, 0.45), (0.38, 0.40, 0.62), (0.47, 0.30, 0.38), (0.55, 0.38, 0.52), (0.64, 0.28, 0.34)];
    for (final (x, bw, bh) in blocks) {
      final rect = Rect.fromLTWH(w * x, h * (1 - bh) - 18, w * bw * 0.22, h * bh);
      canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(3)), fill);
      for (var r = 0; r < 5; r++) {
        for (var c = 0; c < 2; c++) {
          canvas.drawRect(
            Rect.fromLTWH(rect.left + 5 + c * (rect.width - 10) / 2, rect.top + 8 + r * 13, rect.width * 0.28, 5),
            win,
          );
        }
      }
    }
  }

  void _hills(Canvas canvas, double w, double h) {
    for (final (alpha, lift, amp) in [(0.20, 34.0, 14.0), (0.30, 18.0, 10.0)]) {
      final path = Path()
        ..moveTo(0, h)
        ..lineTo(0, h - lift)
        ..cubicTo(w * 0.25, h - lift - amp, w * 0.5, h - lift + amp, w * 0.75, h - lift - amp * 0.4)
        ..cubicTo(w * 0.88, h - lift - amp, w * 0.95, h - lift, w, h - lift - amp * 0.5)
        ..lineTo(w, h)
        ..close();
      canvas.drawPath(path, Paint()..color = primary.withValues(alpha: alpha));
    }
    final tree = Paint()..color = primary.withValues(alpha: 0.38);
    final trunk = Paint()..color = primary.withValues(alpha: 0.5);
    for (final x in [0.05, 0.12, 0.9, 0.96]) {
      final c = Offset(w * x, h - 52);
      canvas.drawRect(Rect.fromCenter(center: c.translate(0, 22), width: 3, height: 26), trunk);
      canvas.drawCircle(c, 15, tree);
      canvas.drawCircle(c.translate(-8, 8), 10, tree);
      canvas.drawCircle(c.translate(8, 8), 10, tree);
    }
  }

  void _route(Canvas canvas, double w, double h, double vanX, double vanW, double base, Offset pin) {
    final start = Offset(arrival ? vanX : vanX + vanW, base - 4);
    final end = pin.translate(0, 26);
    final path = Path()
      ..moveTo(start.dx, start.dy)
      ..cubicTo(
        (start.dx + end.dx) / 2,
        base + 8,
        (start.dx + end.dx) / 2,
        end.dy - 10,
        end.dx,
        end.dy,
      );
    final paint = Paint()
      ..color = primary
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 4;
    if (!arrival) {
      canvas.drawPath(path, paint);
      return;
    }
    // Arrival: the remaining way is dotted.
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 12) {
        canvas.drawPath(metric.extractPath(d, d + 5), paint..strokeWidth = 3.5);
      }
    }
  }

  void _pin(Canvas canvas, Offset tip) {
    final head = tip.translate(0, -2);
    final c = head.translate(0, -22);
    final body = Path()
      ..addOval(Rect.fromCircle(center: c, radius: 17))
      ..moveTo(c.dx - 14, c.dy + 9)
      ..lineTo(head.dx, head.dy + 24)
      ..lineTo(c.dx + 14, c.dy + 9)
      ..close();
    canvas.drawShadow(body, Colors.black, 2, false);
    canvas.drawPath(body, Paint()..color = primary);
    if (!arrival) {
      canvas.drawCircle(c, 6.5, Paint()..color = Colors.white);
      return;
    }
    // Finish flag: a checkered 4x3 square inside the pin head.
    const n = 4;
    const cell = 5.0;
    final origin = c.translate(-n * cell / 2, -1.5 * cell);
    for (var r = 0; r < 3; r++) {
      for (var k = 0; k < n; k++) {
        canvas.drawRect(
          Rect.fromLTWH(origin.dx + k * cell, origin.dy + r * cell, cell, cell),
          Paint()..color = (r + k).isEven ? Colors.white : primary.withValues(alpha: 0.55),
        );
      }
    }
  }

  void _van(Canvas canvas, Offset base, double vw) {
    canvas.save();
    // The van is drawn facing right; arrival mirrors it to face the flag on the left.
    canvas.translate(arrival ? base.dx + vw : base.dx, 0);
    if (arrival) canvas.scale(-1, 1);
    final u = vw / 150;
    const left = 0.0;
    final top = base.dy - 84 * u;
    final floor = base.dy - 16 * u;
    canvas.drawOval(
      Rect.fromLTWH(left + 4 * u, base.dy - 8 * u, vw - 8 * u, 10 * u),
      Paint()..color = Colors.black.withValues(alpha: 0.16),
    );
    final body = Path()
      ..moveTo(left, floor)
      ..lineTo(left, top + 30 * u)
      ..quadraticBezierTo(left, top + 12 * u, left + 14 * u, top + 8 * u)
      ..lineTo(left + 92 * u, top + 4 * u)
      ..quadraticBezierTo(left + 104 * u, top + 6 * u, left + 114 * u, top + 30 * u)
      ..lineTo(left + 142 * u, top + 42 * u)
      ..quadraticBezierTo(left + 150 * u, top + 46 * u, left + 150 * u, top + 56 * u)
      ..lineTo(left + 150 * u, floor)
      ..close();
    canvas.drawShadow(body, Colors.black, 2, false);
    canvas.drawPath(body, Paint()..color = Colors.white);
    final glass = Paint()..color = primary.withValues(alpha: 0.4);
    for (final (x, gw) in [(10.0, 36.0), (52.0, 36.0)]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(left + x * u, top + 18 * u, gw * u, 24 * u), Radius.circular(5 * u)),
        glass,
      );
    }
    final front = Path()
      ..moveTo(left + 94 * u, top + 18 * u)
      ..quadraticBezierTo(left + 102 * u, top + 18 * u, left + 106 * u, top + 30 * u)
      ..lineTo(left + 122 * u, top + 42 * u)
      ..lineTo(left + 94 * u, top + 42 * u)
      ..close();
    canvas.drawPath(front, glass);
    canvas.drawRect(Rect.fromLTWH(left, top + 52 * u, vw, 5 * u), Paint()..color = primary.withValues(alpha: 0.75));
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(left + 141 * u, top + 48 * u, 9 * u, 6 * u), Radius.circular(2 * u)),
      Paint()..color = const Color(0xFFFFD96B),
    );
    for (final cx in [32.0, 116.0]) {
      final c = Offset(left + cx * u, floor);
      canvas.drawCircle(c, 14 * u, Paint()..color = const Color(0xFF263238));
      canvas.drawCircle(c, 6 * u, Paint()..color = const Color(0xFFCFD8DC));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TripPainter old) =>
      old.primary != primary || old.arrival != arrival || old.dark != dark;
}
