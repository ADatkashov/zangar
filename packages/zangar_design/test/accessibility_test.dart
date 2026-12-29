import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'catalog/catalog.dart';

double _ratio(Color a, Color b) {
  final (la, lb) = (a.computeLuminance(), b.computeLuminance());
  return la > lb ? (la + 0.05) / (lb + 0.05) : (lb + 0.05) / (la + 0.05);
}

void main() {
  setUpAll(loadCatalogFonts);

  for (final locale in catalogLocales) {
    for (final dark in [false, true]) {
      testWidgets('$locale ${dark ? 'dark' : 'light'}: tap targets, labels and rendered contrast', (tester) async {
        final semantics = tester.ensureSemantics();
        sizeView(tester, const Size(393, 1400));
        await tester.pumpWidget(catalog(locale: locale, dark: dark));
        await tester.pumpAndSettle();
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        semantics.dispose();
      });
    }

    testWidgets('$locale: no overflow on a small phone at 200 % text', (tester) async {
      sizeView(tester, const Size(320, 640));
      await tester.pumpWidget(catalog(locale: locale, dark: false, textScale: 2));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  test('app theme accents keep WCAG AA for button labels, containers and links', () {
    final themes = {
      'pro light': (ZTokenProLight.primary, ZTokenProLight.onPrimary, ZTokenProLight.primaryContainer, ZTokenProLight.onPrimaryContainer, ZTokenProLight.background),
      'pro dark': (ZTokenProDark.primary, ZTokenProDark.onPrimary, ZTokenProDark.primaryContainer, ZTokenProDark.onPrimaryContainer, ZTokenProDark.background),
      'business light': (ZTokenBusinessLight.primary, ZTokenBusinessLight.onPrimary, ZTokenBusinessLight.primaryContainer, ZTokenBusinessLight.onPrimaryContainer, ZTokenBusinessLight.background),
      'business dark': (ZTokenBusinessDark.primary, ZTokenBusinessDark.onPrimary, ZTokenBusinessDark.primaryContainer, ZTokenBusinessDark.onPrimaryContainer, ZTokenBusinessDark.background),
    };
    themes.forEach((name, t) {
      final (primary, onPrimary, container, onContainer, background) = t;
      expect(_ratio(primary, onPrimary), greaterThanOrEqualTo(4.5), reason: '$name primary button');
      expect(_ratio(container, onContainer), greaterThanOrEqualTo(4.5), reason: '$name container');
      expect(_ratio(primary, background), greaterThanOrEqualTo(4.5), reason: '$name link on background');
    });
  });
}
