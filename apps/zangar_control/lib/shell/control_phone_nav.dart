import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'control_section.dart';

/// One bottom tab; a null [glyph] is «Ещё» (three dots), which the shared glyph set does not have.
class ControlPhoneTab {
  const ControlPhoneTab({required this.key, required this.glyph, required this.label, required this.active});
  final Key key;
  final ZV31Glyph? glyph;
  final String label;
  final bool active;
}

/// Icons of `V3/NavBar/Control`; the Beauty direction names the same slots «Записи», «Отзывы», «Салоны».
ZV31Glyph controlTabGlyph(ControlSection section, {bool beauty = false}) => switch (section) {
  ControlSection.overview => ZV31Glyph.home,
  ControlSection.problems => ZV31Glyph.inbox,
  ControlSection.orders => beauty ? ZV31Glyph.inbox : ZV31Glyph.list,
  ControlSection.search => ZV31Glyph.search,
  ControlSection.reviews => ZV31Glyph.list,
  ControlSection.business => ZV31Glyph.store,
  _ => ZV31Glyph.clipboard,
};

/// `V3/NavBar/Control` (Figma 127:100038): the work bar of `ZV31NavBar` with the «Ещё» dots, which need no glyph
/// there once the shared set carries them.
class ControlPhoneNav extends StatelessWidget {
  const ControlPhoneNav({super.key, required this.tabs, required this.onSelected});
  final List<ControlPhoneTab> tabs;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = zangarV31Theme(ZV31Family.work, Theme.of(context).brightness);
    final z = theme.extension<ZV31>()!;
    // Enlarged labels take the height out of the space under them, so short screens keep their content.
    final foot = MediaQuery.textScalerOf(context).scale(10) > 12 ? 12.0 : 20.0;
    return Theme(
      data: theme,
      child: Material(
        color: z.surface,
        shape: Border(top: BorderSide(color: z.divider)),
        // Tab labels stay near their base size, as the frames and the platform bars do.
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: Padding(
            padding: EdgeInsets.fromLTRB(8, 0, 8, math.max(foot, MediaQuery.viewPaddingOf(context).bottom)),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [for (final (i, tab) in tabs.indexed) Expanded(child: _tab(z, i, tab))],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tab(ZV31 z, int index, ControlPhoneTab tab) {
    final color = tab.active ? z.primary : z.inkMuted;
    return Semantics(
      selected: tab.active,
      button: true,
      child: InkResponse(
        key: tab.key,
        onTap: () => onSelected(index),
        containedInkWell: true,
        highlightShape: BoxShape.rectangle,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 32, height: 3, color: tab.active ? z.primary : null),
            const SizedBox(height: 6),
            SizedBox(
              height: 28,
              child: Center(
                child: tab.glyph == null
                    ? CustomPaint(size: const Size.square(24), painter: _Dots(color))
                    : ZV31Icon(tab.glyph!, size: 24, color: color),
              ),
            ),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                tab.label,
                maxLines: 1,
                style: ZV31Text.microStrong.copyWith(color: tab.active ? z.ink : z.inkMuted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Dots extends CustomPainter {
  const _Dots(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (final x in const [5.0, 12.0, 19.0]) {
      canvas.drawCircle(Offset(x, 12), 1.4, paint);
    }
  }

  @override
  bool shouldRepaint(_Dots old) => old.color != color;
}
