import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Icons, IconButton, MaterialApp, Scaffold;

/// The heart controls wrap their IconButton in `Semantics(checked:)`; this pins the merged node
/// (screen readers and the DEV capture read `checkable`/`checked`).
void main() {
  for (final on in [true, false]) {
    testWidgets('favorite heart exposes checked=$on', (t) async {
      final handle = t.ensureSemantics();
      await t.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Center(
            child: Semantics(
              checked: on,
              button: true,
              label: 'Избранное',
              onTap: () {},
              excludeSemantics: true,
              child: IconButton(tooltip: 'Избранное', onPressed: () {}, icon: const Icon(Icons.favorite_border_rounded)),
            ),
          ),
        ),
      ));
      expect(
        t.getSemantics(find.byWidgetPredicate((w) => w is Semantics && w.properties.checked != null)),
        isSemantics(label: 'Избранное', isButton: true, hasCheckedState: true, isChecked: on, hasTapAction: true),
      );
      handle.dispose();
    });
  }
}
