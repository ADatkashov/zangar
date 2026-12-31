import 'package:material_ui/material_ui.dart';

/// Row icons of Figma 127:245682 that the shared `ZV31Glyph` set does not carry yet: the exported SVG paths on their
/// 20 px grid, stroke 1.333, absolute M, L, H, V, C and Z only.
enum TodayGlyph {
  chat('M3.333 4.167H16.667V14.167H7.5L3.333 17.5V4.167Z'),
  alert('M10 8.333V11.667M10 14.167H10.083M10 2.5L1.667 17.5H18.333L10 2.5Z'),
  shield(
    'M6.667 10L9.167 12.5L13.333 7.5M10 2.5L16.667 5V10C16.667 14.167 13.333 16.667 10 17.5C6.667 16.667 3.333 14.167 '
    '3.333 10V5L10 2.5Z',
  ),
  building(
    'M4.167 17.5V2.5H12.5V17.5M12.5 7.5H15.833V17.5M2.5 17.5H17.5M6.667 5.833H7.5M9.167 5.833H10M6.667 9.167H7.5'
    'M9.167 9.167H10M6.667 12.5H7.5M9.167 12.5H10',
  ),
  wrench(
    'M12.5 3.333C11.779 3.272 11.055 3.399 10.398 3.702C9.742 4.006 9.175 4.474 8.755 5.063C8.335 5.652 8.075 6.34 '
    '8.001 7.059C7.927 7.779 8.041 8.505 8.333 9.167L2.5 15L5 17.5L10.833 11.667C11.567 12.034 12.393 12.177 13.207 '
    '12.077C14.022 11.977 14.788 11.639 15.411 11.105C16.034 10.571 16.486 9.865 16.709 9.075C16.933 8.286 16.918 '
    '7.448 16.667 6.667L14.167 9.167L11.667 6.667L14.167 4.167L12.5 3.333Z',
  ),
  star('M10 2.5L12.25 7.333L17.5 8L13.667 11.583L14.667 16.667L10 14.167L5.333 16.667L6.333 11.583L2.5 8L7.75 7.333L10 2.5Z');

  const TodayGlyph(this.data);
  final String data;
}

class TodayGlyphIcon extends StatelessWidget {
  const TodayGlyphIcon(this.glyph, {super.key, required this.color});
  final TodayGlyph glyph;
  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(size: const Size.square(20), painter: _Painter(glyph, color));
}

class _Painter extends CustomPainter {
  const _Painter(this.glyph, this.color);
  final TodayGlyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final out = Path();
    var x = 0.0, y = 0.0;
    for (final match in RegExp('([MLHVCZ])([^MLHVCZ]*)').allMatches(glyph.data)) {
      final n = [
        for (final v in match[2]!.trim().split(' '))
          if (v.isNotEmpty) double.parse(v),
      ];
      switch (match[1]) {
        case 'M':
          out.moveTo(x = n[0], y = n[1]);
        case 'L':
          out.lineTo(x = n[0], y = n[1]);
        case 'H':
          out.lineTo(x = n[0], y);
        case 'V':
          out.lineTo(x, y = n[0]);
        case 'C':
          out.cubicTo(n[0], n[1], n[2], n[3], x = n[4], y = n[5]);
        case 'Z':
          out.close();
      }
    }
    canvas.scale(size.width / 20);
    canvas.drawPath(
      out,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.333
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_Painter old) => old.glyph != glyph || old.color != color;
}
