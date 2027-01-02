import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The action button of the confirmation that the slide's tap alternative opens.
Finder slideConfirm() => find.descendant(of: find.byKey(const Key('slide-confirm-dialog')), matching: find.byType(FilledButton));

/// Taps a key of the job in work, bringing it into view first.
Future<void> _press(WidgetTester t, Finder f) async {
  if (f.evaluate().isEmpty) {
    await t.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).last);
  }
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

/// «Работа выполнена» of the job screen by its tap alternative; opens the completion review.
Future<void> openCompletion(WidgetTester t) async {
  await _press(t, find.descendant(of: find.byKey(const Key('action-complete')), matching: find.byKey(const Key('slide-alternative'))));
  await _press(t, slideConfirm());
}

/// «Цена и доп. работы» of the job in work.
Future<void> openPrice(WidgetTester t) => _press(t, find.byKey(const Key('job-price')));
