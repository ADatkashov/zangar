import 'package:material_ui/material_ui.dart';

import 'home/zangar_logo.dart';
import 'tokens.g.dart';
import 'v31_theme.dart';

/// The app a [ZV31Logo] names.
enum ZV31App { client, business, pro, control }

/// `V3/Logo` (127:99296): the mark, «ZANGAR» and the app's name — a pill for Business and Pro, a word for Control.
/// The colours default to the theme's; a splash on its own ground passes them. It shrinks instead of overflowing.
class ZV31Logo extends StatelessWidget {
  const ZV31Logo({
    super.key,
    this.app = ZV31App.client,
    this.height = 22,
    this.markColor,
    this.inkColor,
    this.badgeColor,
    this.badgeTextColor,
  });

  final ZV31App app;

  /// The height of the mark; everything else follows it.
  final double height;
  final Color? markColor, inkColor, badgeColor, badgeTextColor;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final unit = height / 22;
    final ink = inkColor ?? z.ink;
    final control = app == ZV31App.control;
    // The Control lockup has a smaller mark and a tighter gap.
    final mark = control ? 20 * unit : height;
    TextStyle text(double size, Color color, FontWeight weight, [double spacing = 0]) => ZV31Text.title.copyWith(
      fontSize: size * unit,
      height: 1.2,
      fontWeight: weight,
      letterSpacing: spacing * unit,
      color: color,
    );
    final pill = switch (app) {
      ZV31App.business => ('BUSINESS', 10.0, 1.5),
      ZV31App.pro => ('PRO', 12.0, 0.0),
      _ => null,
    };
    return Semantics(
      label: switch (app) {
        ZV31App.client => 'ZANGAR',
        ZV31App.business => 'ZANGAR Business',
        ZV31App.pro => 'ZANGAR Pro',
        ZV31App.control => 'ZANGAR Control',
      },
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: (control ? 5 : 7) * unit,
          children: [
            SizedBox(
              width: mark * 1.18,
              height: mark,
              child: CustomPaint(painter: ZangarMarkPainter(markColor ?? z.primary)),
            ),
            Text('ZANGAR', textScaler: TextScaler.noScaling, style: text(20, ink, FontWeight.w800, 0.4)),
            if (control)
              Text(
                'Control',
                textScaler: TextScaler.noScaling,
                style: text(20, markColor ?? z.primary, FontWeight.w700),
              ),
            if (pill != null)
              DecoratedBox(
                decoration: ShapeDecoration(color: badgeColor ?? z.primary, shape: const StadiumBorder()),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 7 * unit, vertical: unit),
                  child: Text(
                    pill.$1,
                    textScaler: TextScaler.noScaling,
                    style: text(pill.$2, badgeTextColor ?? z.onPrimary, FontWeight.w800, pill.$3),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
