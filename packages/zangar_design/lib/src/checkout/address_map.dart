import 'package:material_ui/material_ui.dart';

import '../home/home_tokens.dart';

/// The frame of the address map: rounded corners, the locate button on top. The map itself is passed in (it needs a platform plugin).
class ZMapFrame extends StatelessWidget {
  const ZMapFrame({
    super.key,
    required this.map,
    required this.onLocate,
    required this.locateLabel,
    this.locating = false,
    this.overlay,
    this.heightUnits = 346,
  });
  final Widget map;
  final VoidCallback? onLocate;
  final String locateLabel;
  final bool locating;
  final Widget? overlay;

  /// Frame height in reference pixels (the checkout address map is 346; the saved-address
  /// form map of ref 33 is taller).
  final double heightUnits;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Container(
      margin: EdgeInsets.symmetric(horizontal: u(37)),
      height: u(heightUnits),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(u(36)),
        border: Border.all(color: c.cardBorder, width: 1.2),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(u(35)),
        child: Stack(
          fit: StackFit.expand,
          children: [
            map,
            ?overlay,
            Positioned(
              right: u(18),
              bottom: u(18),
              child: Semantics(
                button: true,
                label: locateLabel,
                child: Material(
                  color: c.card,
                  elevation: 3,
                  shape: const CircleBorder(),
                  child: InkWell(
                    key: const Key('locate-me'),
                    customBorder: const CircleBorder(),
                    onTap: locating ? null : onLocate,
                    child: SizedBox(
                      width: u(92) < 48 ? 48 : u(92),
                      height: u(92) < 48 ? 48 : u(92),
                      child: locating
                          ? Padding(
                              padding: EdgeInsets.all(u(26)),
                              child: CircularProgressIndicator(
                                strokeWidth: 3,
                                color: c.accent,
                              ),
                            )
                          : Icon(
                              Icons.my_location_rounded,
                              size: u(50),
                              color: c.ink,
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The marker drawn at the centre of the map: a violet pin (the map moves under it).
class ZMapPin extends StatelessWidget {
  const ZMapPin({super.key, this.size = 64});
  final double size;

  @override
  Widget build(BuildContext context) {
    final u = context.hpx;
    final s = u(size);
    return SizedBox(
      width: s,
      height: s,
      child: CustomPaint(painter: _PinPainter()),
    );
  }
}

class _PinPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final r = w * 0.42;
    final cx = w / 2, cy = r;
    final path = Path()
      ..addOval(Rect.fromCircle(center: Offset(cx, cy), radius: r))
      ..moveTo(cx - r * 0.78, cy + r * 0.62)
      ..quadraticBezierTo(cx, h * 1.05, cx + r * 0.78, cy + r * 0.62)
      ..close();
    canvas.drawShadow(path, Colors.black54, 3, false);
    canvas.drawPath(path, Paint()..color = const Color(0xFF3809E4));
    canvas.drawCircle(Offset(cx, cy), r * 0.38, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_PinPainter old) => false;
}
