import 'package:material_ui/material_ui.dart';

/// V3.1 line icons (24 px grid, stroke 1.6). The geometry is the SVG path of the Figma `V3/Icon/*` components, moved
/// to the 24 grid where Figma exported it at another size. Absolute M, L, H, V, C and Z only.
enum ZV31Glyph {
  home('M4 11L12 4L20 11V20H15V14H9V20H4V11Z'),
  search(
    'M16 16L21 21M11 4C10.0807 4 9.17049 4.18106 8.32122 4.53284C7.47194 4.88463 6.70026 5.40024 6.05025 6.05025'
    'C5.40024 6.70026 4.88463 7.47194 4.53284 8.32122C4.18106 9.17049 4 10.0807 4 11C4 11.9193 4.18106 12.8295 '
    '4.53284 13.6788C4.88463 14.5281 5.40024 15.2997 6.05025 15.9497C6.70026 16.5998 7.47194 17.1154 8.32122 '
    '17.4672C9.17049 17.8189 10.0807 18 11 18C12.8565 18 14.637 17.2625 15.9497 15.9497C17.2625 14.637 18 12.8565 '
    '18 11C18 9.14348 17.2625 7.36301 15.9497 6.05025C14.637 4.7375 12.8565 4 11 4Z',
  ),
  list('M10 9H14M10 13H14M7 4H17V20H7V4Z'),
  user(
    'M4 21C5 16 19 16 20 21M12 4C10.9391 4 9.92172 4.42143 9.17157 5.17157C8.42143 5.92172 8 6.93913 8 8C8 9.06087 '
    '8.42143 10.0783 9.17157 10.8284C9.92172 11.5786 10.9391 12 12 12C13.0609 12 14.0783 11.5786 14.8284 10.8284'
    'C15.5786 10.0783 16 9.06087 16 8C16 6.93913 15.5786 5.92172 14.8284 5.17157C14.0783 4.42143 13.0609 4 12 4Z',
  ),
  arrowLeft('M20 12H4M10 18L4 12L10 6'),
  chevronRight('M9 5L16 12L9 19'),
  chevronDown('M5 9L12 16L19 9'),
  bell(
    'M10 21H14M6 17V11C6 9.4087 6.63214 7.88258 7.75736 6.75736C8.88258 5.63214 10.4087 5 12 5C13.5913 5 15.1174 '
    '5.63214 16.2426 6.75736C17.3679 7.88258 18 9.4087 18 11V17L20 19H4L6 17Z',
  ),
  mapPin(
    'M12 21C12 21 5 15 5 10C5 8.14348 5.7375 6.36301 7.05025 5.05025C8.36301 3.7375 10.1435 3 12 3C13.8565 3 15.637 '
    '3.7375 16.9497 5.05025C18.2625 6.36301 19 8.14348 19 10C19 15 12 21 12 21ZM12 8C11.4696 8 10.9609 8.21071 '
    '10.5858 8.58579C10.2107 8.96086 10 9.46957 10 10C10 10.5304 10.2107 11.0391 10.5858 11.4142C10.9609 11.7893 '
    '11.4696 12 12 12C12.5304 12 13.0391 11.7893 13.4142 11.4142C13.7893 11.0391 14 10.5304 14 10C14 9.46957 13.7893 '
    '8.96086 13.4142 8.58579C13.0391 8.21071 12.5304 8 12 8Z',
  ),
  clock('M12 7V12L16 14$_ring'),
  info('M12 11V17M12 7V8$_ring'),
  checkCircle('M8 12L11 15L16 9$_ring'),
  errorCircle('M12 7V13M12 16V17$_ring'),
  send('M7 12L4 20L21 12L4 4L7 12M21 12H7'),
  check('M5 12L10 17L19 7'),
  close('M6 6L18 18M18 6L6 18'),
  filter('M4 7H14M18 7H20M4 17H6M10 17H20M14 4V10M6 14V20'),
  star('M12 3L14.7 8.8L21 9.6L16.4 13.9L17.6 20L12 17L6.4 20L7.6 13.9L3 9.6L9.3 8.8L12 3Z', filled: true),
  inbox('M20 13V20H4V13L7 4H17L20 13ZM4 13H9L10 16H14L15 13H20'),
  alert('M12 10V14M12 17H12.1M12 3L2 21H22L12 3Z'),
  wifiOff('M3 3L21 21M5 10C7 8 9 7 12 7M9 14C11 13 13 13 15 14M16 8C17 8.5 18 9 19 10M12 18V19'),
  lock(
    'M8 11V8C8 6.9391 8.4214 5.9217 9.1716 5.1716C9.9217 4.4214 10.9391 4 12 4C13.0609 4 14.0783 4.4214 1'
    '4.8284 5.1716C15.5786 5.9217 16 6.9391 16 8V11M6 11H18V21H6V11Z',
  ),
  calendar('M4 10H20M8 3V8M16 3V8M4 6H20V21H4V6Z'),
  team(
    'M2 21V18C2 16.1435 2.7375 14.363 4.05025 13.0503C5.36301 11.7375 7.14348 11 9 11C10.8565 11 12.637 1'
    '1.7375 13.9497 13.0503C15.2625 14.363 16 16.1435 16 18V21M17 4C17.7956 4 18.5587 4.31607 19.1213 4.8'
    '7868C19.6839 5.44129 20 6.20435 20 7C20 7.79565 19.6839 8.55871 19.1213 9.12132C18.5587 9.68393 17.7'
    '956 10 17 10M19 13C19.9602 13.4149 20.7661 14.1205 21.3043 15.0174C21.8425 15.9144 22.0858 16.9575 2'
    '2 18V21M9 10C10.0609 10 11.0783 9.57857 11.8284 8.82843C12.5786 8.07828 13 7.06087 13 6C13 4.93913 1'
    '2.5786 3.92172 11.8284 3.17157C11.0783 2.42143 10.0609 2 9 2C7.93913 2 6.92172 2.42143 6.17157 3.171'
    '57C5.42143 3.92172 5 4.93913 5 6C5 7.06087 5.42143 8.07828 6.17157 8.82843C6.92172 9.57857 7.93913 1'
    '0 9 10Z',
  ),
  store('M3 10L5 4H19L21 10M4 10V21H20V10M9 21V14H15V21'),
  wallet('M4 7H16M16 7V4L4 7V20H20V7H16ZM15 13H17'),
  clipboard('M8 5H5V21H19V5H16M8 12H16M8 16H14M9 3H15V7H9V3Z');

  const ZV31Glyph(this.data, {this.filled = false});

  static const _ring = 'M12 3C16.97 3 21 7.03 21 12C21 16.97 16.97 21 12 21C7.03 21 3 16.97 3 12C3 7.03 7.03 3 12 3Z';

  final bool filled;

  final String data;

  /// The path on the 24 grid.
  Path get path {
    final out = Path();
    var x = 0.0, y = 0.0;
    for (final match in RegExp('([MLHVCZ])([^MLHVCZ]*)').allMatches(data)) {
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
    return out;
  }
}

/// Draws a [ZV31Glyph]; colour and size default to the ambient [IconTheme]. Decorative unless [semanticLabel] is set.
class ZV31Icon extends StatelessWidget {
  const ZV31Icon(this.glyph, {super.key, this.size, this.color, this.semanticLabel});

  final ZV31Glyph glyph;
  final double? size;
  final Color? color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final side = size ?? theme.size ?? 24;
    return Semantics(
      label: semanticLabel,
      child: CustomPaint(size: Size.square(side), painter: _GlyphPainter(glyph, color ?? theme.color!)),
    );
  }
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.glyph, this.color);

  final ZV31Glyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final path = glyph.path;
    if (glyph.filled) canvas.drawPath(path, Paint()..color = color);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_GlyphPainter old) => old.glyph != glyph || old.color != color;
}
