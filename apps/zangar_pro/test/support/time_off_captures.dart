import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_pro/jobs/jobs_api.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/ui/time_off_add_screen.dart';
import 'package:zangar_pro/ui/time_off_screen.dart';

import 'fake_jobs.dart';
import 'shot.dart';

/// V3.1 captures of «7c · Days off» (9613:84520 and its variants) at the frame size. The picked days are
/// 11–13 of the current month.
void registerTimeOffCaptures() {
  final now = CityTime.now();
  DateTime day(int d) => DateTime(now.year, now.month, d);
  const states = ['list', 'add', 'confirm', 'empty', 'invalid', 'limit', 'gone'];

  Future<void> tap(WidgetTester t, String key) async {
    await t.ensureVisible(find.byKey(Key(key)));
    await t.pumpAndSettle();
    await t.tap(find.byKey(Key(key)));
    await t.pumpAndSettle();
  }

  for (final lang in ['ru', 'kk', 'en']) {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets('capture time off $lang ${mode.name}', skip: !shotsEnabled, (t) async {
        for (final state in states) {
          final api = FakeApi([]);
          if (state != 'empty') {
            api.timeOffData.add(ProTimeOff(id: 'p1', startsOn: day(11), endsOn: day(13)));
          }
          if (state == 'invalid') api.addTimeOffError = const JobsApiException(422, 'invalid_time_off');
          if (state == 'limit') api.addTimeOffError = const JobsApiException(409, 'too_many_periods');
          if (state == 'gone') api.removeTimeOffError = const JobsApiException(404, 'time_off_not_found');
          final adding = const {'add', 'invalid', 'limit'}.contains(state);
          await captureScreen(
            t,
            'v31-timeoff-$state-$lang${mode == ThemeMode.dark ? '-dark' : ''}',
            adding ? TimeOffAddScreen(key: UniqueKey(), api: api) : TimeOffScreen(key: UniqueKey(), api: api),
            logical: const Size(390, 844),
            mode: mode,
            locale: Locale(lang),
            statusInset: 44,
            settle: (t) async {
              await t.pumpAndSettle();
              if (adding) {
                await tap(t, 'time-off-day-${state == 'invalid' ? 13 : 11}-${now.month}');
                await tap(t, 'time-off-day-${state == 'invalid' ? 11 : 13}-${now.month}');
                if (state != 'add') await tap(t, 'time-off-save');
              } else if (state == 'confirm' || state == 'gone') {
                await tap(t, 'time-off-p1');
                if (state == 'gone') {
                  api.timeOffData.clear();
                  await t.tap(find.byType(FilledButton).last);
                  await t.pumpAndSettle();
                }
              }
            },
          );
        }
      });
    }
  }
}
