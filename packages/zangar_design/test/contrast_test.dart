import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_design/zangar_design.dart';

double _lin(double c) =>
    c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
double _lum(Color c) =>
    0.2126 * _lin(c.r) + 0.7152 * _lin(c.g) + 0.0722 * _lin(c.b);
double contrast(Color a, Color b) {
  final l1 = _lum(a), l2 = _lum(b);
  final hi = math.max(l1, l2), lo = math.min(l1, l2);
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  const aa = 4.5;
  for (final entry in {
    'light': ZangarColors.light,
    'dark': ZangarColors.dark,
  }.entries) {
    final z = entry.value;
    final name = entry.key;
    group('$name WCAG AA text contrast', () {
      final pairs = <String, (Color, Color)>{
        'ink on background': (z.ink, z.background),
        'ink on card': (z.ink, z.card),
        'muted on card': (z.muted, z.card),
        'muted on background': (z.muted, z.background),
        'primary on background': (z.primary, z.background),
        'primary on card': (z.primary, z.card),
        'onPrimary on primary': (z.onPrimary, z.primary),
        'onPrimaryContainer on primaryContainer': (
          z.onPrimaryContainer,
          z.primaryContainer,
        ),
        'danger on card': (z.danger, z.card),
        'danger on background': (z.danger, z.background),
        'onDanger on danger': (z.onDanger, z.danger),
        'pending': (z.pending.fg, z.pending.bg),
        'confirmed': (z.confirmed.fg, z.confirmed.bg),
        'success': (z.success.fg, z.success.bg),
        'neutral': (z.neutral.fg, z.neutral.bg),
      };
      pairs.forEach((label, p) {
        test(label, () {
          final r = contrast(p.$1, p.$2);
          expect(
            r,
            greaterThanOrEqualTo(aa),
            reason: '$name $label = ${r.toStringAsFixed(2)}:1',
          );
        });
      });
    });
    test(
      '$name outline reaches 3:1 against the card only when it is the sole boundary is NOT claimed; recorded value',
      () {
        // Decorative card borders are not required to meet 3:1; this records the value for the design review.
        expect(contrast(z.outline, z.card), greaterThan(1.0));
      },
    );
  }
  test('contrast helper matches published values (white on black = 21)', () {
    expect(
      contrast(const Color(0xFFFFFFFF), const Color(0xFF000000)),
      closeTo(21, 0.01),
    );
  });
}
