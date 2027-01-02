import 'package:material_ui/material_ui.dart';

import 'home_tokens.dart';

/// The ZANGAR mark (a flat slanted "Z", Figma `V3.1/Logo` 149:980605) with the wordmark, laid out as the `V3/Logo`
/// lockup 127:99296. Drawn, not an image.
class ZangarLogo extends StatelessWidget {
  const ZangarLogo({super.key, this.height = 48, this.showWordmark = true});
  final double height;
  final bool showWordmark;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final mark = SizedBox(
      width: height * 1.18,
      height: height,
      child: CustomPaint(painter: ZangarMarkPainter(c.accent)),
    );
    if (!showWordmark) return Semantics(label: 'ZANGAR', child: mark);
    return Semantics(
      label: 'ZANGAR',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          mark,
          SizedBox(width: height * 7 / 22),
          Text(
            'ZANGAR',
            textScaler: TextScaler.noScaling,
            style: zHomeText(
              size: height * 20 / 22,
              height: 1,
              weight: FontWeight.w800,
              letterSpacing: 0,
              color: c.logoText,
            ),
          ),
        ],
      ),
    );
  }
}

/// One 10-point outline with round joins in one colour, for a box 1.18 times as wide as it is high.
class ZangarMarkPainter extends CustomPainter {
  const ZangarMarkPainter(this.color);
  final Color color;

  /// The corners of the outline as fractions of its own bounds.
  static const outline = [
    Offset(0.2143, 0),
    Offset(1, 0),
    Offset(0.8867, 0.4010),
    Offset(0.4347, 0.6042),
    Offset(0.7449, 0.6042),
    Offset(0.6326, 1),
    Offset(0, 1),
    Offset(0.1837, 0.6250),
    Offset(0.6929, 0.3958),
    Offset(0.3367, 0.3958),
  ];

  /// Stroke width as a fraction of the height; the outline is inset by half of it, so nothing paints outside the box.
  static const stroke = 0.068;

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.height * stroke;
    final box = (Offset.zero & size).deflate(width / 2);
    final path = Path()
      ..addPolygon([for (final p in outline) Offset(box.left + p.dx * box.width, box.top + p.dy * box.height)], true);
    canvas.drawPath(path, Paint()..color = color);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = width,
    );
  }

  @override
  bool shouldRepaint(ZangarMarkPainter old) => old.color != color;
}
