import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// «ZANGAR BUSINESS» in one line, as on the V3.1 splash (127:140444) and sign-in (127:140457). It shrinks instead of breaking.
class BizWordmark extends StatelessWidget {
  const BizWordmark({super.key, required this.markHeight, required this.color, required this.mark, required this.badge, required this.badgeText});
  final double markHeight;
  final Color color, mark, badge, badgeText;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'ZANGAR Business',
    excludeSemantics: true,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: markHeight * 1.18,
            height: markHeight,
            child: CustomPaint(painter: ZangarMarkPainter(mark)),
          ),
          SizedBox(width: markHeight * 0.24),
          Text(
            'ZANGAR',
            textScaler: TextScaler.noScaling,
            style: ZV31Text.title.copyWith(color: color, fontSize: markHeight, height: 1, fontWeight: FontWeight.w800),
          ),
          SizedBox(width: markHeight * 0.4),
          DecoratedBox(
            decoration: ShapeDecoration(color: badge, shape: const StadiumBorder()),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: markHeight * 0.4, vertical: markHeight * 0.1),
              child: Text(
                'BUSINESS',
                textScaler: TextScaler.noScaling,
                style: ZV31Text.caption.copyWith(color: badgeText, fontSize: markHeight * 0.5, fontWeight: FontWeight.w800, letterSpacing: 1.5),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
