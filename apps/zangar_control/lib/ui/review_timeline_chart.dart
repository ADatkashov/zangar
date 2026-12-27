import 'package:material_ui/material_ui.dart';

/// Average rating (line, 1-5) over the review volume (bars) per server bucket.
class ReviewTimelineChart extends StatelessWidget {
  const ReviewTimelineChart({super.key, required this.points});
  final List<({DateTime date, double? average, int reviews})> points;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: points.map((p) => '${p.date.day}.${p.date.month}: ${p.average?.toStringAsFixed(2) ?? '-'} (${p.reviews})').join('; '),
      child: SizedBox(
        key: const Key('ra-chart'),
        height: 160,
        width: double.infinity,
        child: CustomPaint(painter: _Painter(points, scheme.primary, scheme.primary.withValues(alpha: 0.2))),
      ),
    );
  }
}

class _Painter extends CustomPainter {
  _Painter(this.points, this.line, this.bar);
  final List<({DateTime date, double? average, int reviews})> points;
  final Color line;
  final Color bar;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final maxReviews = points.fold<int>(1, (m, p) => p.reviews > m ? p.reviews : m);
    final slot = size.width / points.length;
    final barPaint = Paint()..color = bar;
    for (var i = 0; i < points.length; i++) {
      final h = size.height * points[i].reviews / maxReviews;
      canvas.drawRect(Rect.fromLTWH(i * slot + slot * 0.2, size.height - h, slot * 0.6, h), barPaint);
    }
    final linePaint = Paint()
      ..color = line
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final path = Path();
    var started = false;
    for (var i = 0; i < points.length; i++) {
      final a = points[i].average;
      if (a == null) continue;
      final dx = i * slot + slot / 2;
      final dy = size.height - size.height * ((a - 1) / 4).clamp(0.0, 1.0);
      if (started) {
        path.lineTo(dx, dy);
      } else {
        path.moveTo(dx, dy);
        started = true;
      }
      canvas.drawCircle(Offset(dx, dy), 3, Paint()..color = line);
    }
    canvas.drawPath(path, linePaint);
  }

  @override
  bool shouldRepaint(_Painter old) => old.points != points;
}
