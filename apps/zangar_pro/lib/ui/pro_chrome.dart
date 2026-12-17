import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';

/// Pro design-reference palette (owner JPEGs in design/home-services/pro). App-local on purpose:
/// shared tokens and the other apps keep their themes.
class ProPalette {
  const ProPalette._();

  static const emerald = Color(0xFF047857);
  static const emeraldBright = Color(0xFF0A8A5C);
  static const tileLight = Color(0xFFE7F4EA);
  static const tileDark = Color(0xFF173325);
  static const navIndicatorLight = Color(0xFFD7F2E1);
  static const navIndicatorDark = Color(0xFF14412E);
  static const switchTrack = Color(0xFF41C95A);
  static const badgeRed = Color(0xFFFF3B30);

  static Color tile(bool dark) => dark ? tileDark : tileLight;
}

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
/// Sub-screen header of the references: the brand lockup row on top, then back arrow + 22 px title
/// (and an optional muted subtitle) - the same composition the job-details screen draws.
AppBar proSubAppBar(BuildContext context, String title, {String? subtitle, Key? backKey}) {
  final z = ZangarColors.of(context);
  return AppBar(
    toolbarHeight: subtitle == null ? 108 : 128,
    automaticallyImplyLeading: false,
    titleSpacing: 0,
    title: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(padding: EdgeInsets.only(left: 16), child: ProBrandRow()),
        const SizedBox(height: 6),
        Row(
          children: [
            BackButton(key: backKey, style: const ButtonStyle(iconSize: WidgetStatePropertyAll(28))),
            const SizedBox(width: 2),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontFamily: 'Manrope', fontSize: 22, fontWeight: FontWeight.w700, color: z.ink, height: 1.25),
              ),
            ),
          ],
        ),
        if (subtitle != null)
          Padding(
            padding: const EdgeInsets.only(left: 52, right: 16),
            child: Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: z.muted)),
          ),
      ],
    ),
  );
}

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
          decoration: BoxDecoration(
            color: ProPalette.emerald,
            borderRadius: BorderRadius.circular(999),
          ),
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

class ProNavItem {
  const ProNavItem({
    required this.itemKey,
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });
  final Key itemKey;
  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

/// Bottom navigation of the references: white bar, the selected tab is a rounded pastel pill
/// around icon + label, bold emerald label. Exactly the items it is given (Pro: four).
class ProBottomNav extends StatelessWidget {
  const ProBottomNav({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelected,
  });
  final List<ProNavItem> items;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final z = ZangarColors.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: Material(
        color: z.card,
        elevation: 0,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(
                color: z.outline.withValues(alpha: 0.35),
                width: 0.5,
              ),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(2, 8, 2, 8),
              child: Row(
                children: [
                  for (var i = 0; i < items.length; i++)
                    Expanded(
                      child: Semantics(
                        selected: i == selected,
                        button: true,
                        label: items[i].label,
                        child: ExcludeSemantics(
                          child: InkWell(
                            key: items[i].itemKey,
                            borderRadius: BorderRadius.circular(20),
                            onTap: () => onSelected(i),
                            child: Container(
                              constraints: BoxConstraints(
                                minHeight: 60 + (scale - 1).clamp(0, 1) * 16,
                              ),
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              padding: const EdgeInsets.symmetric(
                                vertical: 6,
                                horizontal: 2,
                              ),
                              decoration: BoxDecoration(
                                color: i == selected
                                    ? (dark
                                          ? ProPalette.navIndicatorDark
                                          : ProPalette.navIndicatorLight)
                                    : null,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    i == selected
                                        ? items[i].selectedIcon
                                        : items[i].icon,
                                    size: 30,
                                    color: i == selected ? z.primary : z.ink,
                                  ),
                                  const SizedBox(height: 2),
                                  // Scale the label down instead of clipping it: «Расписание» is
                                  // the longest and was cut to «Расписан…» at 360-400 dp.
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      items[i].label,
                                      maxLines: 1,
                                      softWrap: false,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        height: 1.15,
                                        fontWeight: i == selected
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        color: i == selected ? z.primary : z.ink,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Status pill of the references: soft tinted capsule with a status glyph.
class ProStatusPill extends StatelessWidget {
  const ProStatusPill({super.key, required this.status, required this.label, this.big = false});
  final JobStatus status;
  final String label;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final z = ZangarColors.of(context);
    final (IconData icon, Color fg, Color bg) = switch (status) {
      JobStatus.assigned => (Icons.circle, z.primary, dark ? ProPalette.tileDark : const Color(0xFFD3F0DE)),
      JobStatus.accepted => (Icons.check, z.primary, dark ? ProPalette.tileDark : const Color(0xFFD3F0DE)),
      JobStatus.enRoute => (
        Icons.directions_car_filled,
        dark ? const Color(0xFF8CC4F5) : const Color(0xFF1B5FA6),
        dark ? const Color(0xFF16304A) : const Color(0xFFDCEBFA),
      ),
      JobStatus.arrived => (
        Icons.location_on,
        dark ? const Color(0xFF8CC4F5) : const Color(0xFF1B5FA6),
        dark ? const Color(0xFF16304A) : const Color(0xFFDCEBFA),
      ),
      JobStatus.inProgress => (Icons.play_arrow_rounded, dark ? const Color(0xFFB7E37A) : const Color(0xFF2F7D1E), dark ? const Color(0xFF263A14) : const Color(0xFFE2F3CF)),
      JobStatus.completed => (Icons.check, z.ink, dark ? const Color(0xFF2A2D36) : const Color(0xFFEDEBE8)),
      JobStatus.cancelled => (Icons.close, z.danger, dark ? const Color(0xFF3A1A20) : const Color(0xFFFDE6E4)),
    };
    final size = big ? 15.0 : 14.0;
    return Semantics(
      container: true,
      label: label,
      child: ExcludeSemantics(
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: big ? 14 : 12, vertical: 4),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: status == JobStatus.assigned ? 9 : 17, color: fg),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: size, fontWeight: FontWeight.w600, color: fg, height: 1.25),
                ),
              ),
            ],
          ),
        ),
      ),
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
    child: SizedBox.square(dimension: size, child: CustomPaint(painter: _HousePainter(Theme.of(context).scaffoldBackgroundColor))),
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
    final chimney = RRect.fromRectAndRadius(Rect.fromLTRB(o(0.66, 0.0).dx, 0, o(0.75, 0).dx, o(0, 0.3).dy), Radius.circular(s * 0.015));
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
          RRect.fromRectAndRadius(Rect.fromCenter(center: o(0.5, 0.5) + Offset(dx * u * 0.62, dy * u * 0.62 - s * 0.01), width: u, height: u), Radius.circular(u * 0.28)),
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
        style: TextStyle(fontFamily: 'Manrope', fontSize: 46 * scale, fontWeight: FontWeight.w900, letterSpacing: 2.5 * scale, color: const Color(0xFF0F3526), height: 1.1),
      ),
      Text(
        'PRO',
        textScaler: TextScaler.noScaling,
        style: TextStyle(fontFamily: 'Manrope', fontSize: 26 * scale, fontWeight: FontWeight.w500, letterSpacing: 16 * scale, color: ProPalette.emeraldBright, height: 1.3),
      ),
    ],
  );
}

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
    final body = RRect.fromRectAndRadius(Rect.fromLTWH(0, h * 0.12, w * 0.8, h * 0.8), Radius.circular(w * 0.09));
    canvas.drawRRect(body.shift(Offset(0, h * 0.02)), Paint()..color = Colors.black.withValues(alpha: 0.08)..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.03));
    canvas.drawRRect(body, Paint()..color = dark ? const Color(0xFF1E2A27) : Colors.white);
    canvas.drawRRect(body, Paint()..style = PaintingStyle.stroke..strokeWidth = w * 0.035..color = const Color(0xFF0A8A5C));
    final tile = Paint()..color = dark ? const Color(0xFF244A3E) : const Color(0xFFCFEBDD);
    for (var r = 0; r < 2; r++) {
      for (var c = 0; c < 3; c++) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(w * (0.12 + c * 0.2), h * (0.36 + r * 0.22), w * 0.14, h * 0.15), Radius.circular(w * 0.03)),
          tile,
        );
      }
    }
    final ring = Paint()..color = const Color(0xFF0A8A5C)..style = PaintingStyle.stroke..strokeWidth = w * 0.045..strokeCap = StrokeCap.round;
    for (final x in [0.2, 0.55]) {
      canvas.drawLine(Offset(w * x, h * 0.02), Offset(w * x, h * 0.2), ring);
    }
    final badge = Offset(w * 0.78, h * 0.72);
    final br = w * 0.17;
    final color = available ? const Color(0xFF0A8A5C) : const Color(0xFFE1524E);
    canvas.drawCircle(badge, br + w * 0.03, Paint()..color = dark ? const Color(0xFF1E2A27) : Colors.white);
    canvas.drawCircle(badge, br, Paint()..color = color);
    final mark = Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = w * 0.05..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round;
    if (available) {
      canvas.drawPath(
        Path()..moveTo(badge.dx - br * 0.45, badge.dy)..lineTo(badge.dx - br * 0.1, badge.dy + br * 0.35)..lineTo(badge.dx + br * 0.5, badge.dy - br * 0.35),
        mark,
      );
    } else {
      canvas.drawLine(Offset(badge.dx - br * 0.45, badge.dy), Offset(badge.dx + br * 0.45, badge.dy), mark);
    }
    final spark = Paint()..color = const Color(0xFF0A8A5C)..style = PaintingStyle.stroke..strokeWidth = w * 0.03..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(w * 0.86, h * 0.1), Offset(w * 0.9, h * 0.02), spark);
    canvas.drawLine(Offset(w * 0.92, h * 0.18), Offset(w * 1.0, h * 0.14), spark);
  }

  @override
  bool shouldRepaint(_CalendarPainter old) => old.available != available || old.dark != dark;
}

/// Bell illustration of ref 84: soft blob and clouds, mint bell with clapper and spark lines. Drawn, theme-aware.
class ProBellIllustration extends StatelessWidget {
  const ProBellIllustration({super.key, this.size = 220});
  final double size;

  @override
  Widget build(BuildContext context) =>
      SizedBox(width: size, height: size * 0.72, child: CustomPaint(painter: _BellPainter(Theme.of(context).brightness == Brightness.dark)));
}

class _BellPainter extends CustomPainter {
  _BellPainter(this.dark);
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final blob = Paint()..color = dark ? const Color(0xFF173325) : const Color(0xFFDDF4E6);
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
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.04, h * 0.3, w * 0.2, h * 0.09), Radius.circular(h * 0.05)), cloud);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.8, h * 0.7, w * 0.17, h * 0.08), Radius.circular(h * 0.04)), cloud);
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
    final spark = Paint()..color = const Color(0xFF3AAE78)..style = PaintingStyle.stroke..strokeWidth = w * 0.014..strokeCap = StrokeCap.round;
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
    canvas.drawRect(Offset.zero & size, Paint()..color = dark ? const Color(0xFF173325) : const Color(0xFFE3F6EB));
    final p = Paint()..color = const Color(0xFF047857);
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
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.38, h * 0.46, w * 0.2, h * 0.48), Radius.circular(w * 0.02)), door);
    canvas.drawCircle(Offset(w * 0.54, h * 0.72), w * 0.012, glass);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.68, h * 0.5, w * 0.2, h * 0.3), Radius.circular(w * 0.015)), glass);
    final frame = Paint()..color = wall.color..strokeWidth = w * 0.012;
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

/// Centered full-area state (refs 5/9/81–88): scrollable, max-width column with a big
/// title. The shared ZStateView scale (64dp icon, titleMedium) is too small for these
/// mock screens, so Pro renders its states locally (other apps keep the shared widget).
class ProCenteredState extends StatelessWidget {
  const ProCenteredState({
    super.key,
    required this.illustration,
    required this.title,
    this.message,
    this.note,
    this.child,
  });
  final Widget illustration;
  final String title;
  final String? message;
  final String? note;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: box.hasBoundedHeight ? box.maxHeight : 0,
          ),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(ZSpace.lg),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ExcludeSemantics(child: illustration),
                    const SizedBox(height: 14),
                    Text(
                      title,
                      style: const TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    if (message != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        message!,
                        style: t.bodyLarge?.copyWith(color: z.muted),
                        textAlign: TextAlign.center,
                      ),
                    ],
                    if (note != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        note!,
                        style: t.bodyMedium?.copyWith(color: z.muted),
                        textAlign: TextAlign.center,
                      ),
                    ],
                    if (child != null) ...[
                      const SizedBox(height: 14),
                      child!,
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Widget _mintBlob(BuildContext context, double width, double height, Widget child) {
  final z = ZangarColors.of(context);
  return Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          z.primary.withValues(alpha: 0.07),
          z.primary.withValues(alpha: 0.16),
        ],
      ),
      borderRadius: BorderRadius.circular(height / 2),
    ),
    child: Center(child: child),
  );
}

/// Ref 5 waiting illustration: specialist — clock — company medallions on a mint blob.
class ProWaitingIllustration extends StatelessWidget {
  const ProWaitingIllustration({super.key});

  Widget _medallion(BuildContext context, IconData icon, double size) {
    final z = ZangarColors.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: z.card,
        shape: BoxShape.circle,
        border: Border.all(color: z.primary, width: 2),
      ),
      child: Icon(icon, color: z.primary, size: size * 0.52),
    );
  }

  Widget _dots(BuildContext context) {
    final z = ZangarColors.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 3; i++) ...[
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(
              color: z.primary,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 4),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) => _mintBlob(
    context,
    290,
    150,
    Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _medallion(context, Icons.person, 64),
        const SizedBox(width: 10),
        _dots(context),
        const SizedBox(width: 10),
        _medallion(context, Icons.schedule, 54),
        const SizedBox(width: 10),
        _dots(context),
        const SizedBox(width: 10),
        _medallion(context, Icons.apartment, 64),
      ],
    ),
  );
}

/// Ref 9 deactivated illustration: ID badge with a red close badge on a mint blob.
class ProDeactivatedIllustration extends StatelessWidget {
  const ProDeactivatedIllustration({super.key});

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return _mintBlob(
      context,
      260,
      160,
      Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: z.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: z.primary, width: 2),
            ),
            child: Icon(Icons.badge_outlined, color: z.primary, size: 56),
          ),
          Positioned(
            right: -14,
            bottom: -10,
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: z.danger,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.close, color: Colors.white, size: 22),
            ),
          ),
        ],
      ),
    );
  }
}

/// Refs 81–83/85 empty-list illustration: clipboard with checklist rows (or a review
/// card with grey stars) on a mint blob, calendar badge for the orders variant.
class ProClipboardIllustration extends StatelessWidget {
  const ProClipboardIllustration({super.key, this.stars = false});
  final bool stars;

  Widget _bar(BuildContext context, double width) {
    final z = ZangarColors.of(context);
    return Container(
      width: width,
      height: 8,
      decoration: BoxDecoration(
        color: z.skeleton,
        borderRadius: BorderRadius.circular(4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        Container(
          width: 168,
          height: 168,
          decoration: BoxDecoration(
            color: z.primary.withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
        ),
        Container(
          width: 118,
          height: 148,
          padding: const EdgeInsets.fromLTRB(14, 20, 14, 14),
          decoration: BoxDecoration(
            color: z.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: z.primary, width: 2.5),
          ),
          child: stars
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: ProPalette.tile(dark),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.person,
                        color: z.primary.withValues(alpha: 0.55),
                        size: 24,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var i = 0; i < 5; i++) ...[
                          Icon(
                            Icons.star,
                            color: z.outline,
                            size: 15,
                          ),
                          const SizedBox(width: 2),
                        ],
                      ],
                    ),
                    const SizedBox(height: 12),
                    _bar(context, 70),
                    const SizedBox(height: 8),
                    _bar(context, 46),
                  ],
                )
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < 3; i++) ...[
                      Row(
                        children: [
                          Icon(
                            i < 2
                                ? Icons.check_box_outlined
                                : Icons.check_box_outline_blank,
                            color: z.primary.withValues(alpha: i < 2 ? 1 : 0.5),
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          _bar(context, i == 0 ? 58 : 44),
                        ],
                      ),
                      const SizedBox(height: 12),
                    ],
                  ],
                ),
        ),
        Positioned(
          top: -8,
          child: Container(
            width: 46,
            height: 18,
            decoration: BoxDecoration(
              color: z.primary,
              borderRadius: BorderRadius.circular(9),
            ),
          ),
        ),
        if (!stars)
          Positioned(
            top: 8,
            right: 6,
            child: Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: ProPalette.tile(dark),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.calendar_month_outlined,
                color: z.primary,
                size: 26,
              ),
            ),
          ),
      ],
    );
  }
}

/// Ref 86 offline illustration: wifi-off tile on a mint blob.
class ProOfflineIllustration extends StatelessWidget {
  const ProOfflineIllustration({super.key});

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return _mintBlob(
      context,
      280,
      160,
      Container(
        width: 96,
        height: 96,
        decoration: BoxDecoration(
          color: z.card,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Icon(Icons.wifi_off, color: z.primary, size: 52),
      ),
    );
  }
}

/// Ref 87 server-error illustration: stacked server bars with a red warning badge.
class ProServerIllustration extends StatelessWidget {
  const ProServerIllustration({super.key});

  Widget _serverBar(BuildContext context) {
    return Container(
      width: 150,
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF8E97A6),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 8,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.75),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const Spacer(),
          for (var i = 0; i < 3; i++) ...[
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: i == 0 ? const Color(0xFF4ADE80) : const Color(0xFFFACC15),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return _mintBlob(
      context,
      280,
      150,
      Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _serverBar(context),
              const SizedBox(height: 8),
              _serverBar(context),
              const SizedBox(height: 8),
              _serverBar(context),
            ],
          ),
          Positioned(
            right: 28,
            bottom: -8,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: z.danger,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.error_outline,
                color: Colors.white,
                size: 26,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
