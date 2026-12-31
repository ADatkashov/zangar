import 'package:material_ui/material_ui.dart';
import '../ui/control_palette.dart';

/// Smooth area chart of daily order counts (ref 060 «Динамика заказов»): violet line,
/// gradient fill, light gridlines, and the maximum point marked with its value.
class OrderDynamicsPainter extends CustomPainter {
  const OrderDynamicsPainter(this.values, this.gridColor);
  final List<int> values;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty || size.width <= 0) return;
    final grid = Paint()
      ..color = gridColor.withValues(alpha: 0.45)
      ..strokeWidth = 1;
    for (var i = 1; i <= 3; i++) {
      final y = size.height * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final maxV = values.fold<int>(0, (a, b) => a > b ? a : b);
    if (maxV == 0) {
      canvas.drawLine(
        Offset(0, size.height - 1),
        Offset(size.width, size.height - 1),
        grid,
      );
      return;
    }
    Offset point(int i) {
      final x = values.length == 1
          ? size.width / 2
          : size.width * i / (values.length - 1);
      final y = size.height - 8 - (values[i] / maxV) * (size.height - 34);
      return Offset(x, y);
    }

    final line = Path()..moveTo(point(0).dx, point(0).dy);
    for (var i = 1; i < values.length; i++) {
      final prev = point(i - 1);
      final cur = point(i);
      final mid = Offset((prev.dx + cur.dx) / 2, (prev.dy + cur.dy) / 2);
      line.quadraticBezierTo(prev.dx, prev.dy, mid.dx, mid.dy);
    }
    final last = point(values.length - 1);
    line.lineTo(last.dx, last.dy);
    final fill = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    final shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [controlViolet, controlViolet],
    ).createShader(Offset.zero & size);
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            controlViolet.withValues(alpha: 0.32),
            controlViolet.withValues(alpha: 0.03),
          ],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..shader = shader
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    var maxIndex = 0;
    for (var i = 1; i < values.length; i++) {
      if (values[i] > values[maxIndex]) maxIndex = i;
    }
    final p = point(maxIndex);
    canvas.drawCircle(p, 5, Paint()..color = controlViolet);
    canvas.drawCircle(
      p,
      5,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    final label = TextPainter(
      text: TextSpan(
        text: '${values[maxIndex]}',
        style: const TextStyle(
          color: controlViolet,
          fontSize: 13,
          fontWeight: FontWeight.w700,
          fontFamily: 'packages/zangar_design/Manrope', fontFamilyFallback: ['packages/zangar_design/Inter'],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    label.paint(
      canvas,
      Offset(
        (p.dx - label.width / 2).clamp(0, size.width - label.width),
        (p.dy - label.height - 8).clamp(0, size.height),
      ),
    );
  }

  @override
  bool shouldRepaint(OrderDynamicsPainter old) =>
      old.gridColor != gridColor ||
      old.values.length != values.length ||
      _nibling(old.values, values);

  static bool _nibling(List<int> a, List<int> b) {
    for (var i = 0; i < a.length && i < b.length; i++) {
      if (a[i] != b[i]) return true;
    }
    return false;
  }
}

/// Donut of order statuses (ref 060): colored arcs, total in the center.
class OrderStatusPainter extends CustomPainter {
  const OrderStatusPainter(
    this.segments, {
    required this.totalLabel,
    required this.ink,
    required this.muted,
  });
  final List<(Color, int)> segments;
  final String totalLabel;
  final Color ink;
  final Color muted;

  @override
  void paint(Canvas canvas, Size size) {
    final total = segments.fold<int>(0, (a, e) => a + e.$2);
    if (total == 0) return;
    final radius = size.shortestSide / 2 - 15;
    final rect = Rect.fromCircle(
      center: Offset(size.width / 2, size.height / 2),
      radius: radius,
    );
    var start = -3.141592653589793 / 2;
    final gap = segments.length > 1 ? 0.03 : 0.0;
    for (final (color, value) in segments) {
      final sweep = 6.283185307179586 * value / total;
      canvas.drawArc(
        rect,
        start,
        sweep - gap,
        false,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 24
          ..strokeCap = StrokeCap.butt,
      );
      start += sweep;
    }
    final totalPainter = TextPainter(
      text: TextSpan(
        text: '$total',
        style: TextStyle(
          color: ink,
          fontSize: 21,
          fontWeight: FontWeight.w800,
          fontFamily: 'packages/zangar_design/Manrope', fontFamilyFallback: ['packages/zangar_design/Inter'],
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    )..layout(maxWidth: size.width);
    final labelPainter = TextPainter(
      text: TextSpan(
        text: totalLabel,
        style: TextStyle(color: muted, fontSize: 11, fontFamily: 'packages/zangar_design/Manrope', fontFamilyFallback: ['packages/zangar_design/Inter']),
      ),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    )..layout(maxWidth: size.width);
    final cy = size.height / 2;
    totalPainter.paint(
      canvas,
      Offset(
        (size.width - totalPainter.width) / 2,
        cy - totalPainter.height / 2 - 8,
      ),
    );
    labelPainter.paint(
      canvas,
      Offset(
        (size.width - labelPainter.width) / 2,
        cy + totalPainter.height / 2 - 6,
      ),
    );
  }

  @override
  bool shouldRepaint(OrderStatusPainter old) =>
      old.totalLabel != totalLabel ||
      old.segments.length != segments.length ||
      _differs(old.segments, segments);

  static bool _differs(List<(Color, int)> a, List<(Color, int)> b) {
    for (var i = 0; i < a.length && i < b.length; i++) {
      if (a[i] != b[i]) return true;
    }
    return false;
  }
}
