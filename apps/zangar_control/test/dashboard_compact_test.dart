import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/shell/overview_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'support_test.dart' show FakeSupport;
import 'ui_test.dart' show FakeApi;

/// DEV capture (run 50973836452) showed the period chips clipped and overlapped by the date on a phone.
void main() {
  testWidgets(
    'compact dashboard: period chips and date range never overlap and every chip is reachable',
    (t) async {
      await t.binding.setSurfaceSize(const Size(360, 780));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(
        MaterialApp(
          theme: zangarLightTheme(),
          locale: const Locale('en'),
          supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Scaffold(
            body: OverviewScreen(
              disputes: FakeApi([]),
              support: FakeSupport(),
              onDisputes: () {},
              onSupport: () {},
            ),
          ),
        ),
      );
      await t.pumpAndSettle();

      final chips = t.getRect(find.byKey(const Key('period-chips')));
      final range = t.getRect(find.byKey(const Key('period-range')));
      expect(
        chips.bottom <= range.top,
        isTrue,
        reason: 'range must sit below the chip row, not on top of it',
      );

      await t.ensureVisible(find.byKey(const Key('period-month')));
      await t.tap(find.byKey(const Key('period-month')));
      await t.pumpAndSettle();
      expect(
        t.widget<ChoiceChip>(find.byKey(const Key('period-month'))).selected,
        isTrue,
      );
    },
  );
}
