import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('${brightness.name}: ZHomeColors follows a V3.1 theme only when asked to', (tester) async {
      addTearDown(() => zHomeFollowsV31 = false);
      late ZHomeColors colors;
      late ZV31 v31;
      final probe = Builder(
        builder: (context) {
          colors = ZHomeColors.of(context);
          return const SizedBox();
        },
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: probe,
        ),
      );
      expect(colors, same(brightness == Brightness.dark ? ZHomeColors.dark : ZHomeColors.light));
      await tester.pumpWidget(const SizedBox()); // no theme animation from the V2 app
      await tester.pumpWidget(MaterialApp(theme: zangarV31Theme(ZV31Family.client, brightness), home: probe));
      expect(colors, same(brightness == Brightness.dark ? ZHomeColors.dark : ZHomeColors.light));
      await tester.pumpWidget(const SizedBox());
      zHomeFollowsV31 = true;
      await tester.pumpWidget(
        MaterialApp(
          theme: zangarV31Theme(ZV31Family.client, brightness),
          home: Builder(
            builder: (context) {
              v31 = ZV31.of(context);
              return probe;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect((colors.page, colors.accent, colors.ink), (v31.bg, v31.primary, v31.ink));
    });
  }

  test('zHomeText takes the family an app chose', () {
    final before = zHomeFontFamily;
    addTearDown(() => zHomeFontFamily = before);
    expect(zHomeText(size: 14).fontFamily, 'packages/zangar_design/Manrope');
    zHomeFontFamily = zV31FontFamily;
    expect(zHomeText(size: 14).fontFamily, zV31FontFamily);
    expect(zHomeText(size: 14).fontFamilyFallback, ['packages/zangar_design/Inter']);
  });
}
