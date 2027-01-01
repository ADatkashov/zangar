import 'package:material_ui/material_ui.dart';

// Checks for layouts that put texts side by side: with large text or a narrow phone a column can get narrower
// than one word, which Flutter then breaks in the middle without reporting an overflow.

/// The width of [text] on one line at the current text scale.
double lineWidth(BuildContext context, String text, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: DefaultTextStyle.of(context).style.merge(style)),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

/// Whether every word of [texts] fits in [width], so that none is broken in the middle.
bool wordsFit(BuildContext context, Iterable<String> texts, TextStyle style, double width) =>
    texts.expand((t) => t.split(RegExp(r'[ \n]+'))).every((word) => lineWidth(context, word, style) <= width);

/// A label that shrinks where one of its words is wider than the space, instead of breaking it.
class UnbrokenText extends StatelessWidget {
  const UnbrokenText(this.text, {super.key, required this.style});
  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        if (wordsFit(context, [text], style, box.maxWidth)) {
          return Text(text, textAlign: TextAlign.center, style: style);
        }
        return FittedBox(fit: BoxFit.scaleDown, child: Text(text, maxLines: 1, style: style));
      });
}
