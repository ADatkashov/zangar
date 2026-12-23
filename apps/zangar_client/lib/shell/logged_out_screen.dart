import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';

/// Shown right after a real sign-out ("До новых встреч!", ref 46): sign in again, register
/// (the same phone-OTP flow creates the account server-side), or return to the guest shell —
/// the app never forces the phone form on someone who just left. The bottom skyline is drawn
/// shapes, not a photograph, matching the reference illustration's style.
class LoggedOutScreen extends StatelessWidget {
  const LoggedOutScreen({super.key, required this.onSignIn, required this.onContinueAsGuest});

  final VoidCallback onSignIn;
  final VoidCallback onContinueAsGuest;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final h = ZHomeColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // The register pill needs a visible lavender against the pale page (the tile token is
    // near-white in light theme), adapted for dark.
    final registerFill = Color(isDark ? 0xFF2E2A4A : 0xFFE9E2FF);
    return Scaffold(
      key: const Key('logged-out'),
      backgroundColor: h.page,
      body: Stack(
        children: [
          Positioned(top: -90, right: -70, width: 260, height: 260, child: DecoratedBox(decoration: BoxDecoration(color: h.tile.withValues(alpha: 0.7), shape: BoxShape.circle))),
          Positioned(top: 190, left: -130, width: 180, height: 180, child: DecoratedBox(decoration: BoxDecoration(color: h.tile.withValues(alpha: 0.5), shape: BoxShape.circle))),
          const Positioned(left: 0, right: 0, bottom: 0, height: 240, child: CustomPaint(painter: _SkylinePainter())),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                children: [
                  const Spacer(flex: 3),
                  const _FourPetalMark(size: 84),
                  const SizedBox(height: 28),
                  Text(s['loggedOutTitle'], key: const Key('logged-out-title'), textAlign: TextAlign.center, style: zHomeText(size: 32, weight: FontWeight.w800, color: h.ink, height: 1.15)),
                  const SizedBox(height: 12),
                  Text(s['loggedOutBody'], textAlign: TextAlign.center, style: zHomeText(size: 15.5, weight: FontWeight.w500, color: h.hint, height: 1.35)),
                  const SizedBox(height: 36),
                  InkWell(
                    key: const Key('logged-out-signin'),
                    onTap: onSignIn,
                    borderRadius: BorderRadius.circular(28),
                    child: Container(
                      height: 56,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight, colors: [Color(0xFF6D28D9), Color(0xFF4F46E5)]),
                        borderRadius: BorderRadius.circular(28),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.person_outline_rounded, size: 24, color: Colors.white),
                          const SizedBox(width: 10),
                          Flexible(child: Text(s['loggedOutButton'], maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: 16.5, weight: FontWeight.w600, color: Colors.white))),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  InkWell(
                    key: const Key('logged-out-register'),
                    onTap: onSignIn,
                    borderRadius: BorderRadius.circular(28),
                    child: Container(
                      height: 56,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: registerFill, borderRadius: BorderRadius.circular(28)),
                      child: Text(s['loggedOutRegister'], style: zHomeText(size: 16, weight: FontWeight.w600, color: h.ink)),
                    ),
                  ),
                  const SizedBox(height: 18),
                  InkWell(
                    key: const Key('logged-out-guest'),
                    onTap: onContinueAsGuest,
                    borderRadius: BorderRadius.circular(12),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.arrow_back_rounded, size: 20, color: h.accent),
                          const SizedBox(width: 8),
                          Flexible(child: Text(s['loggedOutHome'], maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: 15, weight: FontWeight.w600, color: h.ink))),
                        ],
                      ),
                    ),
                    ),
                  ),
                  const Spacer(flex: 7),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Ref 46 brand mark: four violet petals meeting at the center.
class _FourPetalMark extends StatelessWidget {
  const _FourPetalMark({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final d = size * 0.54;
    Widget petal(double left, double top, Color color) => Positioned(
          left: left,
          top: top,
          child: Container(width: d, height: d, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        );
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        children: [
          petal(0, 0, const Color(0xFF7C3AED)),
          petal(size - d, 0, const Color(0xFFB79CFF)),
          petal(0, size - d, const Color(0xFFA855F7)),
          petal(size - d, size - d, const Color(0xFF6D28D9)),
        ],
      ),
    );
  }
}

/// Lavender mountain-and-city skyline with the Kok Tobe tower (drawn, no photo asset).
class _SkylinePainter extends CustomPainter {
  const _SkylinePainter();

  Paint _fill(Color c) => Paint()
    ..style = PaintingStyle.fill
    ..color = c;

  void _poly(Canvas canvas, List<Offset> pts, Paint paint) {
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final p in pts.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final base = size.height * 0.84;
    Offset o(double x, double y) => Offset(w * x, size.height * y);

    // Far snowy range.
    _poly(canvas, [o(0, 0.62), o(0.16, 0.42), o(0.30, 0.58), o(0.46, 0.40), o(0.60, 0.60), o(0.74, 0.44), o(0.88, 0.58), o(1, 0.48), o(1, 0.84), o(0, 0.84)], _fill(const Color(0xFFDCD4F7)));
    final snow = _fill(const Color(0xFFFFFFFF).withValues(alpha: 0.85));
    _poly(canvas, [o(0.16, 0.42), o(0.185, 0.50), o(0.14, 0.50)], snow);
    _poly(canvas, [o(0.46, 0.40), o(0.485, 0.48), o(0.435, 0.49)], snow);
    _poly(canvas, [o(0.74, 0.44), o(0.765, 0.52), o(0.72, 0.52)], snow);

    // Near hill under the tower.
    _poly(canvas, [o(0.60, 0.84), o(0.68, 0.66), o(0.78, 0.62), o(0.88, 0.66), o(0.96, 0.84)], _fill(const Color(0xFFC0B1EC)));

    // City blocks along the baseline (fixed rhythm, no randomness).
    const blocks = <(double, double, double)>[
      // (left fraction, width fraction, height fraction of size.height)
      (0.015, 0.045, 0.16),
      (0.070, 0.034, 0.11),
      (0.112, 0.052, 0.19),
      (0.172, 0.040, 0.13),
      (0.220, 0.058, 0.22),
      (0.286, 0.042, 0.15),
      (0.336, 0.050, 0.18),
      (0.394, 0.036, 0.12),
      (0.438, 0.054, 0.20),
      (0.500, 0.040, 0.14),
      (0.548, 0.046, 0.17),
      (0.862, 0.048, 0.13),
      (0.918, 0.040, 0.16),
      (0.964, 0.030, 0.11),
    ];
    for (var i = 0; i < blocks.length; i++) {
      final (left, bw, bh) = blocks[i];
      final paint = _fill(i.isEven ? const Color(0xFFA08EDB) : const Color(0xFF8F7CD2));
      canvas.drawRect(Rect.fromLTWH(w * left, base - size.height * bh, w * bw, size.height * bh), paint);
    }

    // Kok Tobe tower: tapered shaft + spire on the hill.
    final tower = _fill(const Color(0xFF7C68C9));
    _poly(canvas, [o(0.792, 0.66), o(0.798, 0.40), o(0.802, 0.40), o(0.808, 0.66)], tower);
    canvas.drawCircle(o(0.80, 0.395), 5, tower);
    canvas.drawLine(o(0.80, 0.39), o(0.80, 0.16), Paint()..color = const Color(0xFF7C68C9)..strokeWidth = 2);
    canvas.drawRect(Rect.fromLTWH(w * 0.782, size.height * 0.645, w * 0.036, size.height * 0.035), tower);

    // Pale foreground band.
    _poly(canvas, [o(0, 0.88), o(0.25, 0.845), o(0.55, 0.875), o(0.8, 0.85), o(1, 0.87), o(1, 1), o(0, 1)], _fill(const Color(0xFFEFEAFB)));
  }

  @override
  bool shouldRepaint(covariant _SkylinePainter oldDelegate) => false;
}
