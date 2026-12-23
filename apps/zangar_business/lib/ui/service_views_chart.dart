import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';

/// Line + soft area chart of the daily view counts (ref 41). Pure paint over the real
/// `daily` series: no smoothing invented data, axis labels are real dates and counts.
class ServiceViewsChart extends StatelessWidget {
  const ServiceViewsChart({super.key, required this.daily, this.height = 180});
  final List<ServiceDailyPoint> daily;
  final double height;

  static String shortDate(String iso) {
    final p = iso.split('-');
    return p.length == 3 ? '${p[2]}.${p[1]}' : iso;
  }

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final style = DefaultTextStyle.of(context).style.copyWith(fontSize: 11, color: z.muted, fontWeight: FontWeight.w400, letterSpacing: 0);
    final n = daily.length;
    final labelIdx = n == 0 ? <int>[] : {0, n ~/ 2, n - 1}.toList()..sort();
    return Column(
      children: [
        SizedBox(
          height: height,
          width: double.infinity,
          child: CustomPaint(painter: _ChartPainter(daily, z.primary, z.outline, style)),
        ),
        const SizedBox(height: ZSpace.xs),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [for (final i in labelIdx) Text(shortDate(daily[i].date), style: style)],
        ),
      ],
    );
  }
}

class _ChartPainter extends CustomPainter {
  _ChartPainter(this.daily, this.color, this.grid, this.style);
  final List<ServiceDailyPoint> daily;
  final Color color;
  final Color grid;
  final TextStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    var top = 0;
    for (final d in daily) {
      if (d.views > top) top = d.views;
    }
    // A round axis top so the grid reads as 0 / ¼ / ½ / ¾ / full.
    final axis = top <= 4 ? 4 : ((top + 3) ~/ 4) * 4;
    const left = 28.0;
    final w = size.width - left;
    final h = size.height - 8;
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final y = 4 + h - h * i / 4;
      canvas.drawLine(Offset(left, y), Offset(size.width, y), gridPaint);
      final tp = TextPainter(text: TextSpan(text: '${axis * i ~/ 4}', style: style), textDirection: TextDirection.ltr)..layout();
      tp.paint(canvas, Offset(0, y - tp.height / 2));
    }
    if (daily.isEmpty) return;
    Offset at(int i) => Offset(left + (daily.length == 1 ? w / 2 : w * i / (daily.length - 1)), 4 + h - h * daily[i].views / axis);
    final line = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < daily.length; i++) {
      line.lineTo(at(i).dx, at(i).dy);
    }
    final area = Path.from(line)
      ..lineTo(at(daily.length - 1).dx, 4 + h)
      ..lineTo(at(0).dx, 4 + h)
      ..close();
    canvas.drawPath(area, Paint()..color = color.withValues(alpha: .12));
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round,
    );
    // Markers only on sparse series so a 90-day line stays clean.
    if (daily.length <= 14) {
      for (var i = 0; i < daily.length; i++) {
        canvas.drawCircle(at(i), 4, Paint()..color = Colors.white);
        canvas.drawCircle(
          at(i),
          4,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_ChartPainter old) => old.daily != daily || old.color != color;
}
