import 'package:material_ui/material_ui.dart';

import 'phone_number.dart';

/// Small flag drawn in code (no image assets): the four countries the field offers.
class PhoneFlag extends StatelessWidget {
  const PhoneFlag(this.country, {super.key, this.width = 28, this.height = 20});
  final PhoneCountry country;
  final double width, height;

  @override
  Widget build(BuildContext context) => country.isInternational
      ? Icon(Icons.public, size: height + 2)
      : ExcludeSemantics(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: CustomPaint(size: Size(width, height), painter: _FlagPainter(country.iso)),
          ),
        );
}

class _FlagPainter extends CustomPainter {
  const _FlagPainter(this.iso);
  final String iso;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    void band(Color color, double top, double bottom) => canvas.drawRect(Rect.fromLTRB(0, h * top, w, h * bottom), Paint()..color = color);
    switch (iso) {
      case 'RU':
        band(Colors.white, 0, 1 / 3);
        band(const Color(0xFF0039A6), 1 / 3, 2 / 3);
        band(const Color(0xFFD52B1E), 2 / 3, 1);
      case 'UZ':
        band(const Color(0xFF0099B5), 0, .32);
        band(Colors.white, .32, .68);
        band(const Color(0xFF1EB53A), .68, 1);
      case 'KG':
        canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFE8112D));
        canvas.drawCircle(Offset(w / 2, h / 2), h * .26, Paint()..color = const Color(0xFFFFEF00));
      default:
        canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF00AFCA));
        final c = Offset(w / 2, h / 2);
        final sun = Paint()
          ..color = const Color(0xFFFEC50C)
          ..strokeWidth = 1;
        canvas.drawCircle(c, h * .2, sun);
        for (var i = 0; i < 16; i++) {
          final a = i * 3.14159265 / 8;
          canvas.drawLine(c + Offset.fromDirection(a, h * .26), c + Offset.fromDirection(a, h * .36), sun);
        }
    }
  }

  @override
  bool shouldRepaint(_FlagPainter old) => old.iso != iso;
}
