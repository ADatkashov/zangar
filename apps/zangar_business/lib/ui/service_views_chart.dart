import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'biz_colors.dart';
import 'strings.dart';

/// Line + soft area chart of the daily view counts (ref 41). Pure paint over the real
/// `daily` series: no smoothed or invented data; the bubble labels the latest day.
class ServiceViewsChart extends StatelessWidget {
  const ServiceViewsChart({super.key, required this.daily, this.height = 150});
  final List<ServiceDailyPoint> daily;
  final double height;

  static String shortDate(String iso, String lang) {
    final p = iso.split('-');
    if (p.length != 3) return iso;
    final months = lang == 'kk' ? monthsKk : lang == 'en' ? monthsEn : monthsRu;
    return '${int.parse(p[2])} ${months[int.parse(p[1]) - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final lang = Strings.of(context).lang;
    final style = DefaultTextStyle.of(context).style.copyWith(fontSize: 11, color: z.muted, fontWeight: FontWeight.w400, letterSpacing: 0);
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _ChartPainter(daily, [for (final d in daily) shortDate(d.date, lang)], z.primary, z.outline, style)),
    );
  }
}

class _ChartPainter extends CustomPainter {
  _ChartPainter(this.daily, this.dates, this.color, this.grid, this.style);
  final List<ServiceDailyPoint> daily;
  final List<String> dates;
  final Color color;
  final Color grid;
  final TextStyle style;

  static const left = 28.0;
  static const top = 30.0; // room for the latest-day bubble
  static const bottom = 20.0; // date labels

  TextPainter _text(String text, TextStyle s) => TextPainter(
    text: TextSpan(text: text, style: s),
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    var peak = 0;
    for (final d in daily) {
      if (d.views > peak) peak = d.views;
    }
    // Four equal round steps (multiples of five once the counts allow), as in ref 41.
    final axis = peak <= 20 ? (peak <= 4 ? 4 : ((peak + 3) ~/ 4) * 4) : ((peak + 19) ~/ 20) * 20;
    final w = size.width - left - 16;
    final h = size.height - top - bottom;
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final y = top + h - h * i / 4;
      canvas.drawLine(Offset(left, y), Offset(size.width, y), gridPaint);
      final tp = _text('${axis * i ~/ 4}', style);
      tp.paint(canvas, Offset(0, y - tp.height / 2));
    }
    final n = daily.length;
    if (n == 0) return;
    Offset at(int i) => Offset(left + 8 + (n == 1 ? w / 2 : w * i / (n - 1)), top + h - h * daily[i].views / axis);
    // Every day on a week, otherwise five evenly spaced dates ending on the latest one.
    final labelled = n <= 8 ? List.generate(n, (i) => i) : [for (var k = 0; k < 5; k++) ((n - 1) * k / 4).round()];
    for (final i in labelled) {
      final tp = _text(dates[i], style);
      final x = (at(i).dx - tp.width / 2).clamp(0.0, size.width - tp.width);
      tp.paint(canvas, Offset(x, size.height - tp.height));
    }
    final line = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < n; i++) {
      line.lineTo(at(i).dx, at(i).dy);
    }
    final area = Path.from(line)
      ..lineTo(at(n - 1).dx, top + h)
      ..lineTo(at(0).dx, top + h)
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
    final ring = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    // Markers only on sparse series so a 30- or 90-day line stays clean.
    for (var i = n <= 14 ? 0 : n - 1; i < n; i++) {
      canvas.drawCircle(at(i), 4, Paint()..color = Colors.white);
      canvas.drawCircle(at(i), 4, ring);
    }
    _bubble(canvas, size, at(n - 1), '${daily.last.views}\n${dates.last}');
  }

  void _bubble(Canvas canvas, Size size, Offset point, String text) {
    final tp = _text(text, style.copyWith(color: Colors.white, fontWeight: FontWeight.w700));
    final width = tp.width + 16;
    final height = tp.height + 6;
    final x = (point.dx - width + 8).clamp(0.0, size.width - width);
    final y = (point.dy - height - 8).clamp(0.0, size.height);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, width, height), const Radius.circular(8)), Paint()..color = BizColors.violetDeep);
    tp.paint(canvas, Offset(x + 8, y + 3));
  }

  @override
  bool shouldRepaint(_ChartPainter old) => old.daily != daily || old.dates.join() != dates.join() || old.color != color;
}
