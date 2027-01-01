import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/ui/calendar_screen.dart';
import 'package:zangar_business/ui/schedule_screen.dart';
import 'package:zangar_business/ui/specialist_schedule_screen.dart';

import 'calendar_fixtures.dart';
import 'order_fixtures.dart' show FakeApi;

final _day = DateTime(2026, 12, 30);

Future<FakeApi> _pump(WidgetTester t, {String lang = 'ru', Size size = const Size(390, 1600), double scale = 1, Brightness brightness = Brightness.light, Widget? home}) async {
  t.view.devicePixelRatio = 2;
  t.view.physicalSize = size * 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  t.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
  t.platformDispatcher.localesTestValue = [Locale(lang)];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  final api = calendarDayFixture(_day);
  await t.pumpWidget(
    MaterialApp(
      theme: ThemeData.light(),
      darkTheme: ThemeData.dark(),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: home ?? CalendarScreen(api: api, initialDay: _day),
    ),
  );
  await t.pumpAndSettle();
  return api;
}

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(find.byKey(Key(key)));
  await t.pumpAndSettle();
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('day: a row narrows the list to one specialist and back', (t) async {
    await _pump(t);
    expect(find.text('Все мастера · 6 заказов'), findsOneWidget);
    await _tap(t, 'calendar-row-sp1');
    expect(find.text('Ерлан С. · 2 заказа'), findsOneWidget);
    expect(find.byKey(const Key('calendar-order-o2')), findsNothing);
    await _tap(t, 'calendar-all-staff');
    expect(find.byKey(const Key('calendar-order-o2')), findsOneWidget);
  });

  testWidgets('day: an unassigned block goes to the picker and assigns', (t) async {
    final api = await _pump(t);
    await _tap(t, 'calendar-block-o4');
    await _tap(t, 'pick-confirm');
    expect(api.calls.where((c) => c.startsWith('assign:o4:')), hasLength(1));
  });

  testWidgets('day: an assigned block opens the sheet; reschedule only where the server allows it', (t) async {
    await _pump(t);
    await _tap(t, 'calendar-block-o2');
    expect(find.byKey(const Key('calendar-sheet-open')), findsOneWidget);
    expect(find.byKey(const Key('calendar-sheet-reschedule')), findsNothing);
    await _tap(t, 'calendar-sheet-close');
    await _tap(t, 'calendar-block-o1');
    expect(find.byKey(const Key('calendar-sheet-reschedule')), findsOneWidget);
  });

  testWidgets('week and month: counts, company day off and the way to a day', (t) async {
    await _pump(t);
    await _tap(t, 'calendar-mode-week');
    expect(find.text('6 заказов · 2 без мастера'), findsOneWidget);
    expect(find.text('Выходной компании'), findsOneWidget);
    await _tap(t, 'calendar-week-row-2');
    expect(find.byKey(const Key('calendar-order-o7')), findsOneWidget);
    await _tap(t, 'calendar-mode-month');
    expect(find.text('Декабрь 2026'), findsOneWidget);
    await _tap(t, 'calendar-next');
    expect(find.text('Январь 2027'), findsOneWidget);
  });

  testWidgets('every mode and the sheet fit 320dp at 200% text in three languages, light and dark', (t) async {
    for (final lang in ['ru', 'kk', 'en']) {
      for (final brightness in Brightness.values) {
        await t.pumpWidget(const SizedBox());
        await _pump(t, lang: lang, size: const Size(320, 640), scale: 2, brightness: brightness);
        for (final key in ['calendar-mode-week', 'calendar-mode-month', 'calendar-mode-day', 'calendar-block-o1']) {
          await _tap(t, key);
          expect(t.takeException(), isNull, reason: '$lang $brightness $key');
        }
        await _tap(t, 'calendar-sheet-close');
      }
    }
  });

  testWidgets('hours editors fit 320dp at 200% text in three languages, light and dark', (t) async {
    for (final lang in ['ru', 'kk', 'en']) {
      for (final brightness in Brightness.values) {
        for (final screen in [
          ScheduleScreen(api: calendarDayFixture(_day)),
          SpecialistScheduleScreen(api: calendarDayFixture(_day), specialist: calendarTeam.first),
        ]) {
          await t.pumpWidget(const SizedBox());
          await _pump(t, lang: lang, size: const Size(320, 640), scale: 2, brightness: brightness, home: screen);
          await t.drag(find.byType(ListView), const Offset(0, -1200));
          await t.pumpAndSettle();
          expect(t.takeException(), isNull, reason: '$lang $brightness $screen');
        }
      }
    }
  });
}
