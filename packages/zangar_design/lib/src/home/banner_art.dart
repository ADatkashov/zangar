import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// Vector artwork of the Home banner: neon house outline, armchair, house plant and floor lamp. It is the placeholder of the banner image
/// and is shown whenever the server sends no image for a banner (or the image cannot be loaded). Coordinates follow the 823 x 342 reference.
class ZBannerArt extends StatelessWidget {
  const ZBannerArt({super.key, this.dark = false});
  final bool dark;

  @override
  Widget build(BuildContext context) => CustomPaint(painter: ZBannerArtPainter(dark: dark), size: Size.infinite);
}

class ZBannerArtPainter extends CustomPainter {
  const ZBannerArtPainter({this.dark = false});
  final bool dark;

  static const _w = 823.0, _h = 342.0;

  @override
  void paint(Canvas canvas, Size size) {
    final k = math.min(size.width / _w, size.height / _h);
    canvas.save();
    canvas.translate(size.width - _w * k, size.height - _h * k); // anchored to the bottom-right corner, like the reference
    canvas.scale(k);
    final dim = dark ? 0.78 : 1.0;
    Color c(int v) => Color.lerp(const Color(0xFF000000), Color(v), dim)!;
    Paint fill(Color color) => Paint()..color = color..isAntiAlias = true;
    RRect rr(double l, double t, double r, double b, double rad) => RRect.fromLTRBR(l, t, r, b, Radius.circular(rad));

    // Wall light and floor.
    canvas.drawRect(
      const Rect.fromLTWH(430, 0, 393, 342),
      Paint()..shader = ui.Gradient.linear(const Offset(430, 60), const Offset(823, 200), [const Color(0x00FFFFFF), Color.fromARGB(dark ? 28 : 56, 200, 170, 255)]),
    );
    final floor = Path()
      ..moveTo(330, 342)
      ..lineTo(823, 292)
      ..lineTo(823, 342)
      ..close();
    canvas.drawPath(floor, Paint()..shader = ui.Gradient.linear(const Offset(330, 342), const Offset(823, 300), [const Color(0x006A48D6), c(0xFFC6B3F2)]));

    // Neon house outline with a soft glow.
    final house = Path()
      ..moveTo(537, 190)
      ..lineTo(537, 104)
      ..lineTo(648, 28)
      ..lineTo(770, 104)
      ..lineTo(770, 300);
    canvas.drawPath(house, Paint()..style = PaintingStyle.stroke..strokeWidth = 16..strokeJoin = StrokeJoin.round..color = const Color(0x66C7B2FF)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10));
    canvas.drawPath(house, Paint()..style = PaintingStyle.stroke..strokeWidth = 4.6..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round..color = const Color(0xFFF3EDFF));

    // Soft floor shadows.
    canvas.drawOval(const Rect.fromLTWH(500, 296, 270, 30), Paint()..color = const Color(0x40120660)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));

    // Plant: pot and leaves.
    canvas.drawRRect(rr(497, 250, 531, 314, 9), Paint()..shader = ui.Gradient.linear(const Offset(497, 0), const Offset(531, 0), [c(0xFFEDE7FA), c(0xFFBEB0E6)]));
    canvas.drawOval(const Rect.fromLTWH(497, 244, 34, 12), fill(c(0xFFD8CEF3)));
    void leaf(Offset base, Offset tip, double width, Color color) {
      final mid = Offset.lerp(base, tip, 0.5)!;
      final n = Offset(-(tip.dy - base.dy), tip.dx - base.dx) / (tip - base).distance * width;
      final p = Path()
        ..moveTo(base.dx, base.dy)
        ..quadraticBezierTo(mid.dx + n.dx, mid.dy + n.dy, tip.dx, tip.dy)
        ..quadraticBezierTo(mid.dx - n.dx, mid.dy - n.dy, base.dx, base.dy);
      canvas.drawPath(p, fill(color));
      canvas.drawLine(base, tip, Paint()..color = c(0xFF9FD3A4).withValues(alpha: 0.55)..strokeWidth = 1.4);
    }

    const base = Offset(514, 250);
    leaf(base, const Offset(458, 176), 15, c(0xFF2F6B3F));
    leaf(base, const Offset(480, 142), 16, c(0xFF3C8250));
    leaf(base, const Offset(527, 126), 17, c(0xFF2A6A3E));
    leaf(base, const Offset(575, 150), 16, c(0xFF3A8350));
    leaf(base, const Offset(592, 182), 14, c(0xFF2F6B3F));
    leaf(base, const Offset(540, 150), 14, c(0xFF47975D));

    // Floor lamp: tripod legs, pole, shade and warm light.
    final gold = Paint()..color = c(0xFFD9A441)..style = PaintingStyle.stroke..strokeWidth = 3.4..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(740, 154), const Offset(716, 318), gold);
    canvas.drawLine(const Offset(740, 154), const Offset(746, 318), gold);
    canvas.drawLine(const Offset(740, 154), const Offset(774, 312), gold);
    canvas.drawOval(const Rect.fromLTWH(722, 312, 48, 11), fill(c(0xFFC79332)));
    canvas.drawCircle(const Offset(736, 160), 70, Paint()..shader = ui.Gradient.radial(const Offset(736, 160), 70, const [Color(0x66FFE9B0), Color(0x00FFE9B0)]));
    canvas.drawPath(
      Path()
        ..moveTo(704, 108)
        ..lineTo(770, 108)
        ..lineTo(780, 156)
        ..lineTo(694, 156)
        ..close(),
      Paint()..shader = ui.Gradient.linear(const Offset(694, 108), const Offset(780, 156), [c(0xFFFFFBEF), c(0xFFFFE9B8)]),
    );

    // Armchair.
    final body = c(0xFFD6CBF3), shade = c(0xFFAE9DE0), light = c(0xFFE8E1FA);
    canvas.drawRRect(rr(566, 166, 706, 262, 44), fill(body)); // back
    canvas.drawRRect(rr(524, 214, 584, 306, 28), fill(shade)); // left arm
    canvas.drawRRect(rr(688, 214, 746, 306, 28), fill(shade)); // right arm
    canvas.drawRRect(rr(532, 214, 580, 300, 24), fill(body));
    canvas.drawRRect(rr(692, 214, 740, 300, 24), fill(body));
    canvas.drawRRect(rr(548, 262, 700, 292, 16), fill(light)); // seat cushion
    canvas.drawRRect(rr(540, 284, 710, 306, 10), fill(c(0xFFBBAAEB)));
    canvas.save();
    canvas.translate(640, 218);
    canvas.rotate(-0.12);
    canvas.drawRRect(rr(-42, -30, 42, 30, 12), Paint()..shader = ui.Gradient.linear(const Offset(-42, -30), const Offset(42, 30), [c(0xFF9276F0), c(0xFF6A47D6)]));
    canvas.restore();
    final leg = fill(c(0xFF7A4B35));
    canvas.drawRRect(rr(544, 304, 553, 328, 3), leg);
    canvas.drawRRect(rr(676, 308, 686, 332, 3), leg);
    canvas.restore();
  }

  @override
  bool shouldRepaint(ZBannerArtPainter old) => old.dark != dark;
}
