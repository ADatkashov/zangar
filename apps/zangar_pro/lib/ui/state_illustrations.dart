import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// Layered, code-drawn illustrations of the empty / offline / error states (refs 81-87): a soft
/// blob behind the subject, a paper card with a green outline, and small sparkle accents. Drawn on
/// design-system colours only (no raster), so they scale and follow light/dark themes. They are
/// decorative: ProCenteredState wraps the illustration in ExcludeSemantics, and the standalone
/// notification use wraps it itself.

/// Which orders list the clipboard illustration belongs to (refs 81, 82, 83).
enum ProOrdersArt { assigned, active, history }

class _Pal {
  _Pal(this.z, this.dark)
    : blob = z.primary.withValues(alpha: dark ? 0.22 : 0.13),
      blobDeep = z.primary.withValues(alpha: dark ? 0.34 : 0.24),
      line = z.primary,
      paper = z.card,
      faint = z.skeleton;
  final ZangarColors z;
  final bool dark;
  final Color blob;
  final Color blobDeep;
  final Color line;
  final Color paper;
  final Color faint;

  Paint fill(Color c) => Paint()..color = c;
  Paint stroke(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
}

const _square = Rect.fromLTWH(10, 20, 180, 172);
const _wide = Rect.fromLTWH(10, 6, 240, 160);

typedef _Draw = void Function(Canvas canvas, _Pal pal);

/// Paints [draw] cropped to the virtual [view] rectangle, scaled to [width].
class _Art extends StatelessWidget {
  const _Art({required this.view, required this.width, required this.draw});
  final Rect view;
  final double width;
  final _Draw draw;

  @override
  Widget build(BuildContext context) {
    final pal = _Pal(ZangarColors.of(context), Theme.of(context).brightness == Brightness.dark);
    return SizedBox(
      width: width,
      height: width * view.height / view.width,
      child: CustomPaint(painter: _ArtPainter(view, pal, draw)),
    );
  }
}

class _ArtPainter extends CustomPainter {
  _ArtPainter(this.view, this.pal, this.draw);
  final Rect view;
  final _Pal pal;
  final _Draw draw;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / view.width, size.height / view.height);
    canvas.translate(-view.left, -view.top);
    draw(canvas, pal);
  }

  @override
  bool shouldRepaint(_ArtPainter old) => old.pal.z != pal.z || old.pal.dark != pal.dark || old.draw != draw;
}

void _blob(Canvas c, _Pal p, Rect r, {Color? color}) {
  final w = r.width;
  final h = r.height;
  final o = r.topLeft;
  final path = Path()
    ..moveTo(o.dx + w * 0.08, o.dy + h * 0.5)
    ..cubicTo(o.dx - w * 0.02, o.dy + h * 0.12, o.dx + w * 0.38, o.dy - h * 0.02, o.dx + w * 0.62, o.dy + h * 0.06)
    ..cubicTo(o.dx + w * 0.98, o.dy + h * 0.14, o.dx + w * 1.04, o.dy + h * 0.62, o.dx + w * 0.88, o.dy + h * 0.82)
    ..cubicTo(o.dx + w * 0.66, o.dy + h * 1.06, o.dx + w * 0.14, o.dy + h * 1.0, o.dx + w * 0.08, o.dy + h * 0.5)
    ..close();
  c.drawPath(path, p.fill(color ?? p.blob));
}

void _sparkles(Canvas c, Color color, Offset origin, {double scale = 1}) {
  final paint = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3 * scale
    ..strokeCap = StrokeCap.round;
  for (final a in const [-1.25, -0.8, -0.35]) {
    final d = Offset(math.cos(a), math.sin(a));
    c.drawLine(origin + d * (10 * scale), origin + d * (20 * scale), paint);
  }
}

void _star(Canvas c, Offset at, double r, Paint paint) {
  final path = Path();
  for (var i = 0; i < 10; i++) {
    final rad = i.isEven ? r : r * 0.45;
    final a = -math.pi / 2 + i * math.pi / 5;
    final pt = at + Offset(math.cos(a) * rad, math.sin(a) * rad);
    i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
  }
  c.drawPath(path..close(), paint);
}

void _bar(Canvas c, _Pal p, double x, double y, double w, {Color? color}) => c.drawRRect(
  RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, 5), const Radius.circular(2.5)),
  p.fill(color ?? p.faint),
);

void _calendarGlyph(Canvas c, _Pal p, Offset at, double s) {
  final body = RRect.fromRectAndRadius(
    Rect.fromCenter(center: at, width: s, height: s * 0.9),
    Radius.circular(s * 0.16),
  );
  c.drawRRect(body, p.stroke(p.line, 2.4));
  c.drawLine(at + Offset(-s * 0.5, -s * 0.12), at + Offset(s * 0.5, -s * 0.12), p.stroke(p.line, 2.4));
  c.drawLine(at + Offset(-s * 0.22, -s * 0.58), at + Offset(-s * 0.22, -s * 0.34), p.stroke(p.line, 2.4));
  c.drawLine(at + Offset(s * 0.22, -s * 0.58), at + Offset(s * 0.22, -s * 0.34), p.stroke(p.line, 2.4));
  for (var i = 0; i < 3; i++) {
    c.drawCircle(at + Offset(-s * 0.22 + i * s * 0.22, s * 0.16), 1.6, p.fill(p.line));
  }
}

void _clipboard(Canvas c, _Pal p, {required bool filledChecks}) {
  c.save();
  c.translate(100, 104);
  c.rotate(-0.1);
  c.translate(-100, -104);
  final body = RRect.fromRectAndRadius(const Rect.fromLTWH(54, 40, 92, 120), const Radius.circular(12));
  c.drawRRect(
    body.shift(const Offset(0, 3)),
    Paint()
      ..color = Colors.black.withValues(alpha: 0.07)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
  );
  c.drawRRect(body, p.fill(p.paper));
  c.drawRRect(body, p.stroke(p.line, 3));
  c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(78, 30, 44, 18), const Radius.circular(9)), p.fill(p.line));
  for (var i = 0; i < 3; i++) {
    final y = 68.0 + i * 26;
    final on = filledChecks || i < 2;
    if (on) {
      c.drawCircle(Offset(72, y + 3), 8, p.fill(p.blobDeep));
      final tick = Path()
        ..moveTo(68, y + 3)
        ..lineTo(71, y + 6)
        ..lineTo(77, y);
      c.drawPath(tick, p.stroke(p.line, 2.4));
    } else {
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(72, y + 3), width: 14, height: 14),
          const Radius.circular(4),
        ),
        p.stroke(p.line.withValues(alpha: 0.55), 2),
      );
    }
    _bar(c, p, 88, y, 44 - i * 6.0, color: p.blobDeep);
    _bar(c, p, 88, y + 9, 30, color: p.faint);
  }
  c.restore();
}

void _calendarChip(Canvas c, _Pal p) {
  c.drawCircle(const Offset(146, 62), 24, p.fill(p.blobDeep));
  c.drawCircle(const Offset(146, 62), 24, p.stroke(p.paper, 3));
  _calendarGlyph(c, p, const Offset(146, 62), 22);
}

void _drawAssigned(Canvas c, _Pal p) {
  _blob(c, p, const Rect.fromLTWH(14, 28, 160, 160));
  _clipboard(c, p, filledChecks: false);
  _calendarChip(c, p);
  _sparkles(c, p.line, const Offset(168, 40));
}

void _drawActive(Canvas c, _Pal p) {
  _blob(c, p, const Rect.fromLTWH(14, 24, 160, 160));
  _clipboard(c, p, filledChecks: true);
  final tile = RRect.fromRectAndRadius(const Rect.fromLTWH(118, 120, 58, 46), const Radius.circular(8));
  c.drawRRect(tile, p.fill(p.paper));
  c.drawRRect(tile, p.stroke(p.line, 2.8));
  c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(118, 120, 58, 12), const Radius.circular(8)), p.fill(p.line));
  for (var r = 0; r < 2; r++) {
    for (var k = 0; k < 4; k++) {
      c.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(125 + k * 12.0, 138 + r * 13.0, 8, 8), const Radius.circular(2)),
        p.fill(r == 1 && k == 3 ? p.line : p.blobDeep),
      );
    }
  }
  _sparkles(c, p.line, const Offset(40, 34), scale: 0.8);
}

void _drawHistory(Canvas c, _Pal p) {
  _blob(c, p, const Rect.fromLTWH(10, 34, 172, 140));
  c.save();
  c.translate(96, 100);
  c.rotate(-0.06);
  c.translate(-96, -100);
  final body = RRect.fromRectAndRadius(const Rect.fromLTWH(40, 56, 116, 96), const Radius.circular(12));
  c.drawRRect(
    body.shift(const Offset(0, 3)),
    Paint()
      ..color = Colors.black.withValues(alpha: 0.07)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
  );
  c.drawRRect(body, p.fill(p.paper));
  c.drawRRect(body, p.stroke(p.line, 2.6));
  c.save();
  c.clipRRect(body);
  c.drawRect(const Rect.fromLTWH(40, 56, 116, 26), p.fill(p.blobDeep));
  c.restore();
  for (var i = 0; i < 3; i++) {
    c.drawLine(Offset(66.0 + i * 28, 46), Offset(66.0 + i * 28, 66), p.stroke(p.line, 5));
  }
  for (var r = 0; r < 3; r++) {
    for (var k = 0; k < 4; k++) {
      c.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(52 + k * 25.0, 92 + r * 18.0, 16, 12), const Radius.circular(3)),
        p.fill(p.faint),
      );
    }
  }
  c.restore();
  c.drawCircle(const Offset(142, 138), 24, p.fill(p.paper));
  c.drawCircle(const Offset(142, 138), 24, p.stroke(p.line, 3.4));
  c.drawLine(const Offset(142, 138), const Offset(142, 123), p.stroke(p.line, 3));
  c.drawLine(const Offset(142, 138), const Offset(153, 144), p.stroke(p.line, 3));
  _sparkles(c, p.line, const Offset(166, 52));
}

void _drawBell(Canvas c, _Pal p) {
  c.translate(100, 104);
  c.scale(1.28);
  c.translate(-100, -104);
  _blob(c, p, const Rect.fromLTWH(34, 40, 132, 128));
  for (final cl in const [(Offset(40, 64), 0.9), (Offset(166, 138), 0.8)]) {
    final o = cl.$1;
    final s = cl.$2;
    final paint = p.fill(p.blobDeep);
    c.drawOval(Rect.fromCenter(center: o, width: 36 * s, height: 16 * s), paint);
    c.drawCircle(o + Offset(-4 * s, -8 * s), 9 * s, paint);
    c.drawCircle(o + Offset(8 * s, -6 * s), 7 * s, paint);
  }
  final bell = Path()
    ..moveTo(62, 128)
    ..cubicTo(70, 120, 72, 104, 74, 92)
    ..cubicTo(77, 68, 123, 68, 126, 92)
    ..cubicTo(128, 104, 130, 120, 138, 128)
    ..close();
  c.drawPath(bell, p.fill(p.blobDeep));
  c.drawPath(bell, p.stroke(p.line, 3));
  c.drawOval(Rect.fromCenter(center: const Offset(100, 130), width: 86, height: 14), p.fill(p.blobDeep));
  c.drawOval(Rect.fromCenter(center: const Offset(100, 130), width: 86, height: 14), p.stroke(p.line, 3));
  c.drawCircle(const Offset(100, 66), 7, p.stroke(p.line, 3));
  c.drawCircle(const Offset(100, 146), 8, p.fill(p.line));
  _sparkles(c, p.line, const Offset(142, 74));
}

void _leaf(Canvas c, _Pal p, Offset base, double dir, double len) {
  final path = Path()
    ..moveTo(base.dx, base.dy)
    ..quadraticBezierTo(base.dx + dir * len * 0.5, base.dy - len * 0.9, base.dx + dir * len * 0.1, base.dy - len)
    ..quadraticBezierTo(base.dx - dir * len * 0.1, base.dy - len * 0.35, base.dx, base.dy);
  c.drawPath(path, p.fill(p.blobDeep));
}

void _drawReviews(Canvas c, _Pal p) {
  _blob(c, p, const Rect.fromLTWH(10, 34, 176, 150));
  _leaf(c, p, const Offset(60, 164), -1, 70);
  _leaf(c, p, const Offset(52, 164), 1, 56);
  _leaf(c, p, const Offset(144, 164), 1, 70);
  _leaf(c, p, const Offset(152, 164), -1, 56);
  c.save();
  c.translate(100, 104);
  c.rotate(-0.06);
  c.translate(-100, -104);
  final body = RRect.fromRectAndRadius(const Rect.fromLTWH(56, 38, 88, 118), const Radius.circular(12));
  c.drawRRect(
    body.shift(const Offset(0, 3)),
    Paint()
      ..color = Colors.black.withValues(alpha: 0.07)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
  );
  c.drawRRect(body, p.fill(p.paper));
  c.drawRRect(body, p.stroke(p.line, 3));
  c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(80, 28, 40, 16), const Radius.circular(8)), p.fill(p.line));
  c.drawCircle(const Offset(100, 74), 15, p.fill(p.blobDeep));
  c.drawCircle(const Offset(100, 70), 5.5, p.fill(p.line.withValues(alpha: 0.7)));
  c.drawArc(
    Rect.fromCenter(center: const Offset(100, 88), width: 22, height: 16),
    math.pi,
    math.pi,
    true,
    p.fill(p.line.withValues(alpha: 0.7)),
  );
  for (var i = 0; i < 5; i++) {
    _star(c, Offset(77.0 + i * 11.5, 108), 5.2, p.fill(p.faint));
  }
  _bar(c, p, 74, 124, 52);
  _bar(c, p, 82, 134, 36);
  c.restore();
  _sparkles(c, p.line, const Offset(156, 46));
}

void _drawOffline(Canvas c, _Pal p) {
  _blob(c, p, const Rect.fromLTWH(14, 10, 232, 150));
  final skyline = p.fill(p.blobDeep);
  c.drawPath(
    Path()
      ..moveTo(150, 146)
      ..lineTo(186, 104)
      ..lineTo(204, 122)
      ..lineTo(222, 100)
      ..lineTo(240, 146)
      ..close(),
    p.fill(p.blob.withValues(alpha: p.dark ? 0.5 : 0.7)),
  );
  for (final b in const [
    Rect.fromLTWH(30, 118, 20, 30),
    Rect.fromLTWH(54, 126, 16, 22),
    Rect.fromLTWH(24, 134, 14, 14),
    Rect.fromLTWH(72, 112, 16, 36),
    Rect.fromLTWH(92, 130, 14, 18),
  ]) {
    c.drawRect(b, skyline);
  }
  c.drawRect(const Rect.fromLTWH(46, 70, 5, 56), skyline);
  c.drawOval(Rect.fromCenter(center: const Offset(48.5, 88), width: 16, height: 8), skyline);
  c.drawLine(const Offset(48.5, 70), const Offset(48.5, 56), p.stroke(p.blobDeep, 2.4));
  final tile = RRect.fromRectAndRadius(const Rect.fromLTWH(92, 38, 84, 84), const Radius.circular(22));
  c.drawRRect(
    tile.shift(const Offset(0, 4)),
    Paint()
      ..color = Colors.black.withValues(alpha: 0.08)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
  );
  c.drawRRect(tile, p.fill(p.paper));
  const centre = Offset(134, 102);
  for (var i = 0; i < 3; i++) {
    final r = 12.0 + i * 12;
    c.drawArc(Rect.fromCircle(center: centre, radius: r), -math.pi * 0.78, math.pi * 0.56, false, p.stroke(p.line, 5));
  }
  c.drawCircle(centre, 4, p.fill(p.line));
  c.drawLine(const Offset(106, 52), const Offset(162, 108), p.stroke(p.paper, 11));
  c.drawLine(const Offset(106, 52), const Offset(162, 108), p.stroke(p.line, 5));
  _sparkles(c, p.line, const Offset(176, 38));
}

void _drawServer(Canvas c, _Pal p) {
  _blob(c, p, const Rect.fromLTWH(14, 10, 232, 150), color: p.z.muted.withValues(alpha: p.dark ? 0.18 : 0.14));
  const unit = Color(0xFF8E97A6);
  final rack = p.dark ? const Color(0xFFA3ADBD) : unit;
  for (var i = 0; i < 3; i++) {
    final r = RRect.fromRectAndRadius(Rect.fromLTWH(60, 34.0 + i * 34, 118, 28), const Radius.circular(8));
    c.drawRRect(r, p.fill(rack));
    c.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(70, 44.0 + i * 34, 40, 7), const Radius.circular(3.5)),
      p.fill(Colors.white.withValues(alpha: 0.78)),
    );
    for (var k = 0; k < 3; k++) {
      c.drawCircle(
        Offset(138.0 + k * 11, 48.0 + i * 34),
        3.2,
        p.fill(k == 0 ? const Color(0xFF4ADE80) : const Color(0xFFFACC15)),
      );
    }
  }
  final alert = Path()
    ..moveTo(176, 78)
    ..lineTo(204, 128)
    ..lineTo(148, 128)
    ..close();
  c.drawPath(alert, p.stroke(p.paper, 12));
  c.drawPath(alert, p.fill(p.z.danger));
  c.drawLine(const Offset(176, 94), const Offset(176, 112), p.stroke(Colors.white, 5));
  c.drawCircle(const Offset(176, 120), 3, p.fill(Colors.white));
  _sparkles(c, p.z.danger, const Offset(190, 40));
}

/// Refs 81/82/83: clipboard (assigned), clipboard with calendar tile (active), calendar with a
/// clock (history).
class ProOrdersStateIllustration extends StatelessWidget {
  const ProOrdersStateIllustration(this.art, {super.key, this.size = 240});
  final ProOrdersArt art;
  final double size;

  @override
  Widget build(BuildContext context) => _Art(
    view: _square,
    width: size,
    draw: switch (art) {
      ProOrdersArt.assigned => _drawAssigned,
      ProOrdersArt.active => _drawActive,
      ProOrdersArt.history => _drawHistory,
    },
  );
}

/// Ref 84: bell with clouds on a blob.
class ProBellStateIllustration extends StatelessWidget {
  const ProBellStateIllustration({super.key, this.size = 240});
  final double size;

  @override
  Widget build(BuildContext context) => _Art(view: _square, width: size, draw: _drawBell);
}

/// Ref 85: review card with a placeholder avatar and grey stars between leaves.
class ProReviewsStateIllustration extends StatelessWidget {
  const ProReviewsStateIllustration({super.key, this.size = 240});
  final double size;

  @override
  Widget build(BuildContext context) => _Art(view: _square, width: size, draw: _drawReviews);
}

/// Ref 86: crossed-out wifi tile on a skyline blob.
class ProOfflineStateIllustration extends StatelessWidget {
  const ProOfflineStateIllustration({super.key, this.size = 300});
  final double size;

  @override
  Widget build(BuildContext context) => _Art(view: _wide, width: size, draw: _drawOffline);
}

/// Ref 87: server rack with a red alert triangle.
class ProServerStateIllustration extends StatelessWidget {
  const ProServerStateIllustration({super.key, this.size = 270});
  final double size;

  @override
  Widget build(BuildContext context) => _Art(view: _wide, width: size, draw: _drawServer);
}
