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
                              margin: const EdgeInsets.symmetric(horizontal: 6),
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
                                  Text(
                                    items[i].label,
                                    maxLines: 1,
                                    softWrap: false,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      height: 1.15,
                                      fontWeight: i == selected
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: i == selected ? z.primary : z.ink,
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
