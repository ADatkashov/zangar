import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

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
        colors: [Color(0xFF6244C9), Color(0xFF4C32BF)],
      ).createShader(Offset.zero & size);
    final c = s / 2;
    for (final o in [
      Offset(c, cell / 2),
      Offset(c, s - cell / 2),
      Offset(cell / 2, c),
      Offset(s - cell / 2, c),
    ]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: o, width: cell, height: cell),
          r,
        ),
        paint,
      );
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
              fontFamily: zV31FontFamily,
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
          decoration: BoxDecoration(
            color: ProPalette.accent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: const Text(
            'PRO',
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              color: Colors.white,
              fontFamily: zV31FontFamily,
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
      child: CustomPaint(
        painter: _HousePainter(Theme.of(context).scaffoldBackgroundColor),
      ),
    ),
  );
}

/// Ribbon hexagon of the splash reference: two light ribbons and two darker fold pieces wrap a
/// house-shaped opening (the ground shows through), a chimney and a four-pane window.
/// Coordinates are measured from the owner reference (720 x 735 box).
class _HousePainter extends CustomPainter {
  _HousePainter(this.hole);
  final Color hole;

  static const _w = 720.0, _h = 735.0, _ox = 40.0, _oy = 35.0;

  /// Parses "M x y L x y C x1 y1 x2 y2 x y Z" in reference units into a scaled path.
  static Path _path(String d, double sx, double sy) {
    final t = d.split(RegExp(r'\s+'));
    final p = Path();
    var i = 0;
    double n() => double.parse(t[i++]);
    Offset pt() {
      final x = n(), y = n();
      return Offset((x - _ox) * sx, (y - _oy) * sy);
    }

    while (i < t.length) {
      switch (t[i++]) {
        case 'M':
          final a = pt();
          p.moveTo(a.dx, a.dy);
        case 'L':
          final a = pt();
          p.lineTo(a.dx, a.dy);
        case 'C':
          final a = pt(), b = pt(), c = pt();
          p.cubicTo(a.dx, a.dy, b.dx, b.dy, c.dx, c.dy);
        case 'Z':
          p.close();
      }
    }
    return p;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / _w, sy = size.height / _h;
    Offset o(double x, double y) => Offset((x - _ox) * sx, (y - _oy) * sy);
    void fill(String d, Offset a, Offset b, Color c0, Color c1) =>
        canvas.drawPath(
          _path(d, sx, sy),
          Paint()
            ..isAntiAlias = true
            ..shader = LinearGradient(colors: [c0, c1])
                .createShader(Rect.fromPoints(a, b)),
        );

    fill(
      'M 62 520 C 62 496 82 474 108 464 C 135 454 172 452 205 460 L 455 582 L 668 612 L 486 760 '
      'C 450 778 410 778 372 764 L 82 590 C 66 578 62 552 62 520 Z',
      o(62, 520),
      o(520, 780),
      const Color(0xFF4C32BF),
      const Color(0xFF6244C9),
    );
    fill(
      'M 42 462 L 42 306 C 42 286 54 268 72 256 L 338 58 C 366 34 408 30 440 50 L 580 134 L 400 196 Z',
      o(42, 460),
      o(440, 40),
      const Color(0xFF4C32BF),
      const Color(0xFF7251D1),
    );
    fill(
      'M 400 196 L 500 128 C 530 108 568 112 592 132 L 736 250 C 750 262 757 280 757 302 L 757 458 L 670 404 Z',
      o(420, 200),
      o(757, 300),
      const Color(0xFF34217F),
      const Color(0xFF5639B2),
    );
    fill(
      'M 670 404 L 757 458 C 762 508 744 548 706 582 L 648 626 C 612 652 574 650 540 632 L 455 582 Z',
      o(470, 600),
      o(757, 470),
      const Color(0xFF291962),
      const Color(0xFF4C32BF),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromPoints(o(592, 62), o(670, 200)),
        Radius.circular(14 * sx),
      ),
      Paint()..color = const Color(0xFF34217F),
    );
    final win = Paint()..color = const Color(0xFF4C32BF);
    for (final c in [o(340, 322), o(410, 322), o(340, 393), o(410, 393)]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(c.dx, c.dy, 54 * sx, 54 * sy),
          Radius.circular(14 * sx),
        ),
        win,
      );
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
          fontFamily: zV31FontFamily,
          fontSize: 46 * scale,
          fontWeight: FontWeight.w900,
          letterSpacing: 3.4 * scale,
          color: Theme.of(context).brightness == Brightness.dark
              ? const Color(0xFFEFEDF9)
              : const Color(0xFF322947),
          height: 1.1,
        ),
      ),
      Text(
        'PRO',
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          fontFamily: zV31FontFamily,
          fontSize: 26 * scale,
          fontWeight: FontWeight.w500,
          letterSpacing: 16 * scale,
          color: ProPalette.accentBright,
          height: 1.05,
        ),
      ),
    ],
  );
}

/// Brand lockup of the entry references (SMS code, waiting for link): house-and-wrench mark, "ZANGAR" + "Pro" pill, "Home Services".
class ProLockup extends StatelessWidget {
  const ProLockup({super.key, required this.ink});
  final Color ink;

  @override
  Widget build(BuildContext context) {
    final iconColor = Theme.of(context).brightness == Brightness.dark ? ProPalette.accentBright : ProPalette.accent;
    return Semantics(
      label: 'ZANGAR Pro',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 50,
            height: 50,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(
                  Icons.home_outlined,
                  size: 54,
                  color: iconColor,
                  weight: 700,
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Icon(Icons.build, size: 20, color: iconColor),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'ZANGAR',
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      fontFamily: zV31FontFamily,
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      color: ink,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: ProPalette.accent,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'Pro',
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                      ),
                    ),
                  ),
                ],
              ),
              Text(
                'Home Services',
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  fontSize: 16,
                  color: ink.withValues(alpha: .6),
                  height: 1.1,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}


/// Stacked lockup of the deactivated-account reference: four-leaf mark, "ZANGAR", green "PRO" pill.
class ProStackedLockup extends StatelessWidget {
  const ProStackedLockup({super.key});

  @override
  Widget build(BuildContext context) {
    final ink = Theme.of(context).colorScheme.onSurface;
    return Semantics(
      label: 'ZANGAR Pro',
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ZangarSparkleMark(size: 44, colors: [ProPalette.accentDark, ProPalette.accentMid, ProPalette.accent]),
          const SizedBox(height: 4),
          Text(
            'ZANGAR',
            textScaler: TextScaler.noScaling,
            style: TextStyle(fontFamily: zV31FontFamily, fontSize: 26, fontWeight: FontWeight.w900, color: ink, height: 1.05, letterSpacing: 1),
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
            decoration: BoxDecoration(color: ProPalette.accent, borderRadius: BorderRadius.circular(14)),
            child: const Text(
              'PRO',
              textScaler: TextScaler.noScaling,
              style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: 1.5, height: 1.3),
            ),
          ),
        ],
      ),
    );
  }
}


/// Wordmark lockup of the "linked" reference: "ZANGAR" with the green "Pro" pill and "Home Services" below.
class ProWordmarkLockup extends StatelessWidget {
  const ProWordmarkLockup({super.key, required this.ink});
  final Color ink;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'ZANGAR Pro',
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                'ZANGAR',
                textScaler: TextScaler.noScaling,
                style: TextStyle(fontFamily: zV31FontFamily, fontSize: 34, fontWeight: FontWeight.w900, color: ink, height: 1.1),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 1),
                decoration: BoxDecoration(color: ProPalette.accent, borderRadius: BorderRadius.circular(10)),
                child: const Text(
                  'Pro',
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800, height: 1.2),
                ),
              ),
            ],
          ),
          Text(
            'Home Services',
            textScaler: TextScaler.noScaling,
            style: TextStyle(fontSize: 18, letterSpacing: 0.6, color: ink.withValues(alpha: 0.7)),
          ),
        ],
      ),
    );
  }
}
