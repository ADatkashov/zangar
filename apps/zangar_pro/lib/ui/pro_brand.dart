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
