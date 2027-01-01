import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/ui/admins/admin_parts.dart';
import 'package:zangar_control/ui/control_theme.dart';
import 'package:zangar_design/zangar_design.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (x > y ? x + 0.05 : y + 0.05) / (x > y ? y + 0.05 : x + 0.05);
}

void main() {
  test('the selected tab reads at 4.5:1 in both themes', () {
    for (final base in [zangarLightTheme(), zangarDarkTheme()]) {
      final theme = controlTheme(base);
      final v = theme.extension<ZV31>()!;
      for (final surface in [v.bg, v.surface]) {
        expect(_contrast(theme.tabBarTheme.labelColor!, surface), greaterThanOrEqualTo(4.5));
      }
    }
  });

  testWidgets('the selected underline section tab takes the theme colour in dark', (tester) async {
    final theme = controlTheme(zangarDarkTheme());
    await tester.pumpWidget(MaterialApp(theme: theme, home: Scaffold(body: TopTab(label: 'Tab', selected: true, onTap: () {}))));
    expect(tester.widget<Text>(find.text('Tab')).style!.color, theme.tabBarTheme.labelColor);
  });
}
