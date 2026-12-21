import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';

/// Ref 25: the pre-auth welcome carousel (three slides, dots, continue, sign-in shortcut, register link).
/// Presentation only: sign-in itself is unchanged (phone OTP creates the account server-side, so the
/// register link lands on the same sign-in screen). Shown once per install (persisted in AppSettings).
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key, required this.onDone, required this.langCode, required this.onLanguage});
  final VoidCallback onDone;
  final String langCode;
  final ValueChanged<String> onLanguage;

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  final _page = PageController();
  int _index = 0;

  static const _slides = [
    (icon: Icons.home_repair_service_rounded, title: 'welcome1Title', body: 'welcome1Body'),
    (icon: Icons.event_available_rounded, title: 'welcome2Title', body: 'welcome2Body'),
    (icon: Icons.verified_user_rounded, title: 'welcome3Title', body: 'welcome3Body'),
  ];

  void _next() {
    if (_index < _slides.length - 1) {
      _page.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    } else {
      widget.onDone();
    }
  }

  void _cycleLanguage() {
    const order = ['ru', 'kk', 'en'];
    final next = order[(order.indexOf(widget.langCode) + 1) % order.length];
    widget.onLanguage(next);
  }

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final h = ZHomeColors.of(context);
    return Scaffold(
      key: const Key('welcome'),
      body: Stack(
        children: [
          // Dark theme uses the deep-indigo waves: the light wash made the (dark-adapted) ink invisible.
          Positioned.fill(child: Theme.of(context).brightness == Brightness.dark ? const ZangarWaves.dark() : const ZangarWaves.light()),
          SafeArea(
            child: Stack(children: [
            Column(children: [
          Expanded(
            child: PageView.builder(
              controller: _page,
              itemCount: _slides.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (context, i) {
                final slide = _slides[i];
                final h = ZHomeColors.of(context);
                return LayoutBuilder(builder: (context, box) {
                  // The whole column must fit the PageView height at 400x800 (the house used to
                  // clip into the dots); on short screens it scrolls instead of clipping.
                  final houseW = (box.maxWidth - 32).clamp(200.0, 340.0);
                  return SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: box.maxHeight),
                      child: Column(mainAxisAlignment: MainAxisAlignment.start, children: [
                        SizedBox(height: box.maxHeight >= 520 ? 31 : 8),
                        // The mark's artwork leaves air inside its box; trim it so the wordmark sits as close as in the reference.
                        SizedBox(height: box.maxHeight >= 520 ? 78 : 70, child: OverflowBox(maxHeight: 96, child: ZangarGemMark(size: box.maxHeight >= 520 ? 96 : 84))),
                        Text('ZANGAR', style: zHomeText(size: 36, weight: FontWeight.w800, color: h.ink, letterSpacing: 0.6), textScaler: TextScaler.noScaling),
                        const SizedBox(height: 10),
                        ConstrainedBox(constraints: const BoxConstraints(maxWidth: 270), child: Text(s[slide.title], key: Key('welcome-title-$i'), textAlign: TextAlign.center, style: zHomeText(size: 26, weight: FontWeight.w800, color: h.ink, height: 1.2))),
                        const SizedBox(height: 14),
                        Text(s[slide.body], textAlign: TextAlign.center, style: zHomeText(size: 14, weight: FontWeight.w500, color: h.hint, height: 1.43)),
                        const SizedBox(height: 32),
                        if (i == 0)
                          SizedBox(width: houseW, height: houseW * 220 / 340, child: FittedBox(child: const _HouseIllustration()))
                        else
                          Container(
                            width: 150,
                            height: 150,
                            decoration: BoxDecoration(shape: BoxShape.circle, color: z.primaryContainer),
                            child: Icon(slide.icon, size: 72, color: z.primary),
                          ),
                      ]),
                    ),
                  );
                });
              },
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < _slides.length; i++)
                Container(
                  key: Key('welcome-dot-$i'),
                  width: i == _index ? 10 : 9,
                  height: i == _index ? 10 : 9,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(color: i == _index ? const Color(0xFF5B21D6) : z.primary.withValues(alpha: 0.28), shape: BoxShape.circle),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 22, 16, 8),
            child: InkWell(
              key: const Key('welcome-next'),
              onTap: _next,
              borderRadius: BorderRadius.circular(24),
              child: Container(
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight, colors: [Color(0xFF5B21D6), Color(0xFF4F2BE3)]),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Text(s['welcomeNext'], style: zHomeText(size: 16, weight: FontWeight.w600, color: Colors.white)),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                key: const Key('welcome-signin'),
                onPressed: widget.onDone,
                // The lavender fill is theme-independent, so the label stays dark in both themes.
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFFEBE7FF), foregroundColor: const Color(0xFF1D1B2E), shape: const StadiumBorder()),
                child: Text(s['welcomeSignIn']),
              ),
            ),
          ),
          TextButton(
            key: const Key('welcome-register'),
            onPressed: widget.onDone,
            style: TextButton.styleFrom(foregroundColor: h.ink, minimumSize: const Size(48, 40), textStyle: zHomeText(size: 14, weight: FontWeight.w500, color: h.ink)),
            child: Text.rich(TextSpan(text: '${s['welcomeNoAccount']}  ', children: [TextSpan(text: s['welcomeRegister'], style: TextStyle(color: z.primary, fontWeight: FontWeight.w700))])),
          ),
          const SizedBox(height: 2),
            ]),
            // Reference 25: compact language pill floating top-right over the artwork; the tap target stays 48 dp.
            Positioned(
              top: 3,
              right: 10,
              child: InkWell(
                key: const Key('welcome-lang'),
                onTap: _cycleLanguage,
                borderRadius: BorderRadius.circular(24),
                child: Padding(
                  padding: const EdgeInsets.all(7),
                  child: Container(
                    height: 34,
                    padding: const EdgeInsets.only(left: 10, right: 6),
                    decoration: BoxDecoration(
                      color: h.card,
                      borderRadius: BorderRadius.circular(17),
                      boxShadow: [BoxShadow(color: const Color(0xFF6D28D9).withValues(alpha: 0.10), blurRadius: 12, offset: const Offset(0, 3))],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.language_rounded, size: 18, color: h.ink),
                        const SizedBox(width: 6),
                        Text(widget.langCode.toUpperCase(), style: zHomeText(size: 14, weight: FontWeight.w700, color: h.ink)),
                        Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: h.ink),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            ]),
          ),
        ],
      ),
    );
  }
}

/// Reference 25 centerpiece: a violet-roofed house with warm windows and floating service
/// tiles. Drawn shapes (no bundled artwork): walls, roof gradient, chimney, glowing windows,
/// door, bushes, ground shadow, plus five rounded icon tiles around the house.
class _HouseIllustration extends StatelessWidget {
  const _HouseIllustration();

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    Widget tile({required double left, required double top, required IconData icon, required bool violet}) {
      return Positioned(
        left: left,
        top: top,
        child: Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: violet
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF8B5CF6), Color(0xFF6D28D9)],
                  )
                : null,
            color: violet ? null : Color.lerp(z.primaryContainer, const Color(0xFFD9C4FF), 0.45),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 10, offset: const Offset(0, 4))],
          ),
          child: Icon(icon, size: 28, color: violet ? Colors.white : z.primary),
        ),
      );
    }

    return SizedBox(
      width: 340,
      height: 220,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // The house sits low in the canvas so the floating tiles clear the roof and chimney, as in the reference.
          const Positioned(left: 18, top: 48, width: 304, height: 172, child: CustomPaint(painter: _HousePainter())),
          tile(left: 6, top: 106, icon: Icons.ac_unit_rounded, violet: false),
          tile(left: 58, top: 36, icon: Icons.handyman_rounded, violet: true),
          tile(left: 146, top: 6, icon: Icons.format_paint_rounded, violet: false),
          tile(left: 232, top: 42, icon: Icons.construction_rounded, violet: true),
          tile(left: 281, top: 111, icon: Icons.plumbing_rounded, violet: false),
        ],
      ),
    );
  }
}

class _HousePainter extends CustomPainter {
  const _HousePainter();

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

  void _window(Canvas canvas, Rect r, Paint glow) {
    final paint = Paint()
      ..style = PaintingStyle.fill
      ..color = glow.color;
    canvas.drawRRect(RRect.fromRectAndRadius(r.inflate(5), const Radius.circular(4)), paint);
    canvas.drawRRect(
      RRect.fromRectAndRadius(r, const Radius.circular(3)),
      _fill(const Color(0xFFFFC24B)),
    );
    final frame = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = Colors.white;
    canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(3)), frame);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    Offset o(double x, double y) => Offset(w * x, h * y);

    // Ground shadow.
    canvas.drawOval(Rect.fromCenter(center: o(0.52, 0.93), width: w * 0.78, height: h * 0.09), _fill(Colors.black.withValues(alpha: 0.10)));

    // Back bushes (grey-lavender).
    final bushBack = _fill(const Color(0xFFA9B4C8));
    for (final (cx, cy, r) in [(0.17, 0.82, 0.075), (0.25, 0.87, 0.058), (0.79, 0.82, 0.075), (0.87, 0.87, 0.058)]) {
      canvas.drawCircle(o(cx, cy), w * r, bushBack);
    }

    // Side wall (right, slightly darker) then front wall.
    _poly(canvas, [o(0.76, 0.50), o(0.86, 0.58), o(0.86, 0.88), o(0.76, 0.88)], _fill(const Color(0xFFE4DCF8)));
    canvas.drawRect(Rect.fromLTWH(w * 0.30, h * 0.50, w * 0.46, h * 0.38), _fill(const Color(0xFFF6F3FF)));

    // Gable (attic wall) under the front roof.
    _poly(canvas, [o(0.34, 0.50), o(0.52, 0.36), o(0.70, 0.50)], _fill(const Color(0xFFEFE9FF)));

    // Roof: side plane, then the front plane with a violet gradient.
    _poly(canvas, [o(0.52, 0.26), o(0.86, 0.46), o(0.80, 0.52)], _fill(const Color(0xFF4C1D95)));
    final roofPaint = Paint()
      ..style = PaintingStyle.fill
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF8B5CF6), Color(0xFF6D28D9)],
      ).createShader(Offset.zero & size);
    _poly(canvas, [o(0.24, 0.52), o(0.52, 0.26), o(0.80, 0.52), o(0.74, 0.565), o(0.52, 0.345), o(0.30, 0.565)], roofPaint);

    // Chimney.
    canvas.drawRect(Rect.fromLTWH(w * 0.43, h * 0.17, w * 0.045, h * 0.13), _fill(const Color(0xFF5B21B6)));
    canvas.drawRect(Rect.fromLTWH(w * 0.425, h * 0.16, w * 0.06, h * 0.025), _fill(const Color(0xFF4C1D95)));

    // Windows (warm glow): attic, big left, small right (+ door-side).
    final glow = Paint()
      ..style = PaintingStyle.fill
      ..color = const Color(0xFFFFC24B).withValues(alpha: 0.30);
    _window(canvas, Rect.fromLTWH(w * 0.492, h * 0.435, w * 0.056, h * 0.06), glow);
    final leftWin = Rect.fromLTWH(w * 0.345, h * 0.63, w * 0.165, h * 0.17);
    _window(canvas, leftWin, glow);
    final rightWin = Rect.fromLTWH(w * 0.675, h * 0.63, w * 0.115, h * 0.17);
    _window(canvas, rightWin, glow);
    final divider = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = Colors.white;
    canvas.drawLine(Offset(leftWin.center.dx, leftWin.top), Offset(leftWin.center.dx, leftWin.bottom), divider);
    canvas.drawLine(Offset(rightWin.center.dx, rightWin.top), Offset(rightWin.center.dx, rightWin.bottom), divider);

    // Door + step.
    canvas.drawRect(Rect.fromLTWH(w * 0.562, h * 0.66, w * 0.078, h * 0.22), _fill(const Color(0xFF8D6E63)));
    canvas.drawCircle(o(0.625, 0.78), 2.2, _fill(const Color(0xFFFFC24B)));
    canvas.drawRect(Rect.fromLTWH(w * 0.55, h * 0.88, w * 0.10, h * 0.022), _fill(const Color(0xFFCFC7E8)));

    // Front bushes (green-grey).
    final bushFront = _fill(const Color(0xFF71816D));
    for (final (cx, cy, r) in [(0.30, 0.88, 0.052), (0.50, 0.905, 0.058), (0.78, 0.88, 0.052)]) {
      canvas.drawCircle(o(cx, cy), w * r, bushFront);
    }
  }

  @override
  bool shouldRepaint(covariant _HousePainter oldDelegate) => false;
}
