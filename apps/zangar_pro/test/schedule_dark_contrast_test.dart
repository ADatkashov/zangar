import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

/// Dark mode of the schedule: the row icon tile (`V3/ListRow`) and the soft history button.
void main() {
  test('schedule icons keep 4.5:1 on the dark tiles', () {
    const z = ZV31.workDark;
    expect(_contrast(z.ink, z.surfaceAlt), greaterThan(4.5));
    expect(_contrast(z.onPrimarySoft, z.primarySoft), greaterThan(4.5));
  });
}
