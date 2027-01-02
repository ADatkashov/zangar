import 'package:material_ui/material_ui.dart';

/// The width of the widest word of [texts] as it is drawn here. A tile narrower than this would break a word in
/// the middle, so layouts use it to pick fewer columns.
double widestWord(BuildContext context, Iterable<String> texts, TextStyle style) {
  final painter = TextPainter(
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
  );
  var widest = 0.0;
  for (final text in texts) {
    for (final word in text.split(RegExp(r'\s+'))) {
      painter
        ..text = TextSpan(text: word, style: DefaultTextStyle.of(context).style.merge(style))
        ..layout();
      if (painter.width > widest) widest = painter.width;
    }
  }
  painter.dispose();
  return widest;
}
