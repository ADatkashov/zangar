import 'package:material_ui/material_ui.dart';

import 'pro_palette.dart';

/// The Pro brand mark of the references: four rounded squares in a diamond, emerald gradient.
class ProBrandMark extends StatelessWidget {
  const ProBrandMark({super.key, this.size = 36});
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'ZANGAR',
    child: SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _MarkPainter()),
    ),
  );
}

class _MarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final cell = s * 0.36;
    final r = Radius.circular(cell * 0.38);
    final paint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF22B573), Color(0xFF0E9A63)],
      ).createShader(Offset.zero & size);
    final c = s / 2;
    for (final o in [Offset(c, cell / 2), Offset(c, s - cell / 2), Offset(cell / 2, c), Offset(s - cell / 2, c)]) {
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: o, width: cell, height: cell), r), paint);
    }
  }

  @override
  bool shouldRepaint(_) => false;
}

/// ZANGAR wordmark + PRO pill next to the mark (header of every tab).
class ProBrandRow extends StatelessWidget {
  const ProBrandRow({super.key});

  @override
  Widget build(BuildContext context) {
    final ink = Theme.of(context).colorScheme.onSurface;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const ProBrandMark(size: 36),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            'ZANGAR',
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              fontFamily: 'Manrope',
              fontSize: 23,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
              color: ink,
              height: 1.1,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
          decoration: BoxDecoration(color: ProPalette.emerald, borderRadius: BorderRadius.circular(999)),
          child: const Text(
            'PRO',
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              color: Colors.white,
              fontFamily: 'Manrope',
              fontSize: 14,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.4,
              height: 1.25,
            ),
          ),
        ),
      ],
    );
  }
}

/// Splash/sign-in house mark of refs 1-3: green ribbon hexagon around a house-shaped opening with a
/// chimney and a four-pane window. Drawn (no raster asset); proportions follow the reference.
class ProHouseMark extends StatelessWidget {
  const ProHouseMark({super.key, this.size = 120});
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'ZANGAR PRO',
    child: SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _HousePainter(Theme.of(context).scaffoldBackgroundColor)),
    ),
  );
}

class _HousePainter extends CustomPainter {
  _HousePainter(this.hole);
  final Color hole;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    Offset o(double x, double y) => Offset(x * s, y * s);
    final hex = Path()
      ..moveTo(o(0.5, 0.06).dx, o(0.5, 0.06).dy)
      ..lineTo(o(0.93, 0.3).dx, o(0.93, 0.3).dy)
      ..lineTo(o(0.93, 0.72).dx, o(0.93, 0.72).dy)
      ..lineTo(o(0.5, 0.97).dx, o(0.5, 0.97).dy)
      ..lineTo(o(0.07, 0.72).dx, o(0.07, 0.72).dy)
      ..lineTo(o(0.07, 0.3).dx, o(0.07, 0.3).dy)
      ..close();
    final fill = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF1FB57A), Color(0xFF0A7F55)],
      ).createShader(Offset.zero & size);
    final round = Paint()
      ..shader = fill.shader
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = s * 0.07;
    canvas.drawPath(hex, fill);
    canvas.drawPath(hex, round);
    final chimney = RRect.fromRectAndRadius(
      Rect.fromLTRB(o(0.66, 0.0).dx, 0, o(0.75, 0).dx, o(0, 0.3).dy),
      Radius.circular(s * 0.015),
    );
    canvas.drawRRect(chimney, fill);
    final opening = Path()
      ..moveTo(o(0.5, 0.26).dx, o(0.5, 0.26).dy)
      ..lineTo(o(0.78, 0.46).dx, o(0.78, 0.46).dy)
      ..lineTo(o(0.5, 0.74).dx, o(0.5, 0.74).dy)
      ..lineTo(o(0.2, 0.46).dx, o(0.2, 0.46).dy)
      ..close();
    canvas.drawPath(opening, Paint()..color = hole);
    canvas.drawPath(
      opening,
      Paint()
        ..color = hole
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = s * 0.05,
    );
    final win = Paint()..color = const Color(0xFF0B6B49);
    final u = s * 0.055;
    for (final dx in [-1.0, 1.0]) {
      for (final dy in [-1.0, 1.0]) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: o(0.5, 0.5) + Offset(dx * u * 0.62, dy * u * 0.62 - s * 0.01), width: u, height: u),
            Radius.circular(u * 0.28),
          ),
          win,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_HousePainter old) => old.hole != hole;
}

/// "ZANGAR" heavy wordmark with letter-spaced "PRO" underneath (splash, ref 1).
class ProWordmark extends StatelessWidget {
  const ProWordmark({super.key, this.scale = 1});
  final double scale;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        'ZANGAR',
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          fontFamily: 'Manrope',
          fontSize: 46 * scale,
          fontWeight: FontWeight.w900,
          letterSpacing: 2.5 * scale,
          color: const Color(0xFF0F3526),
          height: 1.1,
        ),
      ),
      Text(
        'PRO',
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          fontFamily: 'Manrope',
          fontSize: 26 * scale,
          fontWeight: FontWeight.w500,
          letterSpacing: 16 * scale,
          color: ProPalette.emeraldBright,
          height: 1.3,
        ),
      ),
    ],
  );
}
