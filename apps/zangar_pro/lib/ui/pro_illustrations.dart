import 'package:material_ui/material_ui.dart';
import 'pro_palette.dart';

/// Calendar illustration of refs 12 and 13 (rings, grid of day tiles) with a round badge: a check while
/// the specialist is available, a red minus while not. Drawn, not an image, so it scales and themes.
class ProCalendarIllustration extends StatelessWidget {
  const ProCalendarIllustration({super.key, required this.available, this.size = 150});
  final bool available;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size * 0.9,
    child: CustomPaint(painter: _CalendarPainter(available, Theme.of(context).brightness == Brightness.dark)),
  );
}

class _CalendarPainter extends CustomPainter {
  _CalendarPainter(this.available, this.dark);
  final bool available;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    const green = Color(0xFF1AA66C);
    const deep = ProPalette.emeraldBright;
    if (!available) {
      // Ref 13: warm blob behind the calendar.
      canvas.drawPath(
        Path()
          ..moveTo(w * 0.02, h * 0.55)
          ..cubicTo(w * -0.04, h * 0.15, w * 0.35, h * -0.02, w * 0.62, h * 0.06)
          ..cubicTo(w * 1.0, h * 0.14, w * 1.04, h * 0.7, w * 0.8, h * 0.88)
          ..cubicTo(w * 0.55, h * 1.04, w * 0.1, h * 0.98, w * 0.02, h * 0.55)
          ..close(),
        Paint()..color = dark ? const Color(0xFF3A2F1B) : const Color(0xFFFDEBD0),
      );
    }
    canvas.save();
    canvas.translate(w * 0.45, h * 0.5);
    canvas.rotate(-0.07);
    canvas.translate(-w * 0.45, -h * 0.5);
    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.14, h * 0.18, w * 0.62, h * 0.66),
      Radius.circular(w * 0.08),
    );
    canvas.drawRRect(
      body.shift(Offset(0, h * 0.02)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.08)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.025),
    );
    canvas.drawRRect(body, Paint()..color = dark ? const Color(0xFF1E2A27) : const Color(0xFFF1F8F4));
    canvas.save();
    canvas.clipRRect(body);
    canvas.drawRect(Rect.fromLTWH(w * 0.14, h * 0.18, w * 0.62, h * 0.15), Paint()..color = green);
    canvas.restore();
    canvas.drawRRect(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.022
        ..color = green,
    );
    final tile = Paint()..color = dark ? const Color(0xFF244A3E) : const Color(0xFFBFE6D2);
    for (var r = 0; r < 2; r++) {
      for (var c = 0; c < 3; c++) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(w * (0.22 + c * 0.17), h * (0.42 + r * 0.19), w * 0.12, h * 0.13),
            Radius.circular(w * 0.025),
          ),
          tile,
        );
      }
    }
    final ring = Paint()
      ..color = deep
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.05
      ..strokeCap = StrokeCap.round;
    for (final x in [0.28, 0.6]) {
      canvas.drawLine(Offset(w * x, h * 0.1), Offset(w * x, h * 0.25), ring);
    }
    canvas.restore();
    final badge = Offset(w * 0.74, h * 0.7);
    final br = w * 0.15;
    final color = available ? const Color(0xFF3DBE7D) : const Color(0xFFE1524E);
    canvas.drawCircle(badge, br + w * 0.03, Paint()..color = dark ? const Color(0xFF1E2A27) : Colors.white);
    canvas.drawCircle(badge, br, Paint()..color = color);
    final mark = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.045
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (available) {
      canvas.drawPath(
        Path()
          ..moveTo(badge.dx - br * 0.45, badge.dy)
          ..lineTo(badge.dx - br * 0.1, badge.dy + br * 0.35)
          ..lineTo(badge.dx + br * 0.5, badge.dy - br * 0.35),
        mark,
      );
    } else {
      canvas.drawLine(Offset(badge.dx - br * 0.45, badge.dy), Offset(badge.dx + br * 0.45, badge.dy), mark);
    }
    final spark = Paint()
      ..color = green
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.025
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(w * 0.84, h * 0.2), Offset(w * 0.88, h * 0.1), spark);
    canvas.drawLine(Offset(w * 0.88, h * 0.3), Offset(w * 0.97, h * 0.26), spark);
  }

  @override
  bool shouldRepaint(_CalendarPainter old) => old.available != available || old.dark != dark;
}

/// Bell illustration of ref 84: soft blob and clouds, mint bell with clapper and spark lines. Drawn, theme-aware.
class ProBellIllustration extends StatelessWidget {
  const ProBellIllustration({super.key, this.size = 220});
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size * 0.72,
    child: CustomPaint(painter: _BellPainter(Theme.of(context).brightness == Brightness.dark)),
  );
}

class _BellPainter extends CustomPainter {
  _BellPainter(this.dark);
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final blob = Paint()..color = dark ? ProPalette.tileDark : ProPalette.tileSelected;
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.12, h * 0.62)
        ..cubicTo(w * 0.05, h * 0.2, w * 0.45, h * 0.0, w * 0.7, h * 0.12)
        ..cubicTo(w * 0.95, h * 0.25, w * 0.92, h * 0.7, w * 0.72, h * 0.8)
        ..cubicTo(w * 0.5, h * 0.95, w * 0.2, h * 0.9, w * 0.12, h * 0.62)
        ..close(),
      blob,
    );
    final cloud = Paint()..color = dark ? const Color(0xFF244A3E) : const Color(0xFFC9ECD8);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.04, h * 0.3, w * 0.2, h * 0.09), Radius.circular(h * 0.05)),
      cloud,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.8, h * 0.7, w * 0.17, h * 0.08), Radius.circular(h * 0.04)),
      cloud,
    );
    final bell = Paint()..color = const Color(0xFF7FD3A8);
    final body = Path()
      ..moveTo(w * 0.3, h * 0.66)
      ..cubicTo(w * 0.3, h * 0.4, w * 0.36, h * 0.2, w * 0.5, h * 0.2)
      ..cubicTo(w * 0.64, h * 0.2, w * 0.7, h * 0.4, w * 0.7, h * 0.66)
      ..close();
    canvas.drawPath(body, bell);
    canvas.drawOval(Rect.fromLTWH(w * 0.24, h * 0.6, w * 0.52, h * 0.14), Paint()..color = const Color(0xFF4DBE8A));
    canvas.drawCircle(Offset(w * 0.5, h * 0.17), w * 0.03, bell);
    canvas.drawCircle(Offset(w * 0.5, h * 0.8), w * 0.05, Paint()..color = const Color(0xFF4DBE8A));
    final spark = Paint()
      ..color = const Color(0xFF3AAE78)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.014
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(w * 0.68, h * 0.18), Offset(w * 0.72, h * 0.08), spark);
    canvas.drawLine(Offset(w * 0.74, h * 0.26), Offset(w * 0.82, h * 0.22), spark);
    canvas.drawLine(Offset(w * 0.76, h * 0.34), Offset(w * 0.84, h * 0.34), spark);
  }

  @override
  bool shouldRepaint(_BellPainter old) => old.dark != dark;
}

/// Neutral avatar placeholder: head and shoulders in emerald over a soft mint ground. The mocks show portraits; there is
/// no photo API and no fake people, so the silhouette says "no photo" honestly. Fills its parent (clip it round).
class ProAvatarSilhouette extends StatelessWidget {
  const ProAvatarSilhouette({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return CustomPaint(painter: _SilhouettePainter(dark), size: Size.infinite);
  }
}

class _SilhouettePainter extends CustomPainter {
  _SilhouettePainter(this.dark);
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawRect(Offset.zero & size, Paint()..color = dark ? ProPalette.tileDark : ProPalette.tileMint);
    final p = Paint()..color = ProPalette.emerald;
    canvas.drawCircle(Offset(w / 2, h * 0.38), w * 0.2, p);
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.14, h)
        ..quadraticBezierTo(w * 0.14, h * 0.62, w / 2, h * 0.62)
        ..quadraticBezierTo(w * 0.86, h * 0.62, w * 0.86, h)
        ..close(),
      p,
    );
  }

  @override
  bool shouldRepaint(_SilhouettePainter old) => old.dark != dark;
}

/// House with door, window and bushes (ref 31 hero «На месте»). Drawn, theme-aware; fills its parent.
class ProHouseIllustration extends StatelessWidget {
  const ProHouseIllustration({super.key});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _HomeScenePainter(Theme.of(context).brightness == Brightness.dark), size: Size.infinite);
}

class _HomeScenePainter extends CustomPainter {
  _HomeScenePainter(this.dark);
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final wall = Paint()..color = dark ? const Color(0xFF1F3B30) : const Color(0xFFD3EFDF);
    final roof = Paint()..color = dark ? const Color(0xFF2B5A46) : const Color(0xFF9ED9BA);
    final door = Paint()..color = const Color(0xFF2FA46E);
    final glass = Paint()..color = dark ? const Color(0xFF2B5A46) : const Color(0xFFEAF8F0);
    final bush = Paint()..color = dark ? const Color(0xFF2A7A57) : const Color(0xFF6CCB98);
    canvas.drawRect(Rect.fromLTWH(w * 0.22, h * 0.38, w * 0.74, h * 0.56), wall);
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.12, h * 0.4)
        ..lineTo(w * 0.58, h * 0.04)
        ..lineTo(w * 1.0, h * 0.4)
        ..lineTo(w * 0.94, h * 0.44)
        ..lineTo(w * 0.58, h * 0.16)
        ..lineTo(w * 0.18, h * 0.46)
        ..close(),
      roof,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.38, h * 0.46, w * 0.2, h * 0.48), Radius.circular(w * 0.02)),
      door,
    );
    canvas.drawCircle(Offset(w * 0.54, h * 0.72), w * 0.012, glass);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.68, h * 0.5, w * 0.2, h * 0.3), Radius.circular(w * 0.015)),
      glass,
    );
    final frame = Paint()
      ..color = wall.color
      ..strokeWidth = w * 0.012;
    canvas.drawLine(Offset(w * 0.78, h * 0.5), Offset(w * 0.78, h * 0.8), frame);
    canvas.drawLine(Offset(w * 0.68, h * 0.65), Offset(w * 0.88, h * 0.65), frame);
    canvas.drawCircle(Offset(w * 0.1, h * 0.78), w * 0.1, bush);
    canvas.drawCircle(Offset(w * 0.22, h * 0.86), w * 0.09, bush);
    canvas.drawCircle(Offset(w * 0.9, h * 0.9), w * 0.08, bush);
    canvas.drawCircle(Offset(w * 0.64, h * 0.92), w * 0.06, bush);
  }

  @override
  bool shouldRepaint(_HomeScenePainter old) => old.dark != dark;
}
