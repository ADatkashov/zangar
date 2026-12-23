import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// WCAG 2.x relative luminance of an opaque colour.
double luminance(Color c) {
  double ch(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

/// WCAG contrast ratio of [fg] over [bg] (fg alpha is composited on bg).
double contrast(Color fg, Color bg) {
  final f = Color.alphaBlend(fg, bg);
  final a = luminance(f), b = luminance(bg);
  return (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05);
}
