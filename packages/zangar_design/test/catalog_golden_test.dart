import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'catalog/catalog.dart';

/// Reference images of the catalog: every locale and theme on a small Android phone and on a tablet.
/// Update deliberately (`flutter test --update-goldens`) and look at the images before committing them.
void main() {
  setUpAll(loadCatalogFonts);

  const sizes = {'phone': Size(360, 1180), 'tablet': Size(834, 1112)};
  for (final MapEntry(key: device, value: size) in sizes.entries) {
    for (final locale in catalogLocales) {
      for (final dark in [false, true]) {
        final name = 'catalog_${device}_${locale}_${dark ? 'dark' : 'light'}';
        testWidgets(name, (tester) async {
          sizeView(tester, size);
          await tester.pumpWidget(catalog(locale: locale, dark: dark));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
        });
      }
    }
  }
}
