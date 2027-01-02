import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/shell/app_settings.dart';
import 'package:zangar_pro/shell/pro_shell.dart';
import 'package:zangar_pro/ui/availability_screen.dart';
import 'package:zangar_pro/ui/work_schedule_screen.dart';

import 'fake_jobs.dart' as ui;
import 'shot.dart';

/// V3.1 frames of the «Schedule» section (127:203424) and the availability sheet (1359:512070).
ui.FakeApi _data() {
  final now = CityTime.now();
  DateTime at(int h, [int d = 0]) => DateTime(now.year, now.month, now.day + d, h);
  Job job(String id, JobStatus st, int h, int day, String title, String number) =>
      ui.job(st, id: id, slot: at(h, day), title: title, orderNumber: number);
  final api = ui.FakeApi([
    job('s1', JobStatus.completed, 11, 0, 'Чистка кондиционера', 'Z-100051'),
    job('s2', JobStatus.accepted, 14, 0, 'Замена смесителя', 'Z-100042'),
    job('s3', JobStatus.accepted, 17, 0, 'Установка розетки', 'Z-100047'),
    job('s4', JobStatus.completed, 10, -2, 'Ремонт розетки', 'Z-100031'),
    job('s5', JobStatus.cancelled, 12, -3, 'Сборка шкафа', 'Z-100027'),
    job('s6', JobStatus.accepted, 10, 1, 'Проверка отопления', 'Z-100055'),
  ]);
  api.scheduleData.addAll([
    for (var d = 1; d <= 4; d++) ProScheduleDay(weekday: d, start: '09:00', end: '19:00'),
    const ProScheduleDay(weekday: 6, start: '10:00', end: '16:00'),
  ]);
  return api;
}

const _frame = Size(390, 844);

void registerScheduleCaptures() {
  Future<void> tap(WidgetTester t, String key) async {
    final f = find.byKey(Key(key));
    if (f.evaluate().isEmpty) return;
    await t.ensureVisible(f.first);
    await t.pumpAndSettle();
    await t.tap(f.first);
    await t.pumpAndSettle();
  }

  for (final (name, keys) in const [
    ('schedule-day', <String>[]),
    ('schedule-week', ['schedule-mode-week']),
    ('schedule-month', ['schedule-mode-month']),
    ('schedule-history', ['schedule-history']),
    ('schedule-filters', ['schedule-history', 'schedule-filter']),
  ]) {
    testWidgets('capture $name', skip: !shotsEnabled, (t) async {
      await captureScreen(
        t,
        name,
        ProShell(api: _data(), settings: AppSettings(), onSignOut: () {}),
        logical: _frame,
        statusInset: 44,
        settle: (t) async {
          await t.pumpAndSettle();
          await tap(t, 'tab-schedule');
          for (final k in keys) {
            if (k == 'schedule-filter') {
              await t.tap(find.byTooltip('Фильтр'));
              await t.pumpAndSettle();
            } else {
              await tap(t, k);
            }
          }
        },
      );
    });
  }

  testWidgets('capture work hours', skip: !shotsEnabled, (t) async {
    final api = _data();
    await captureScreen(
      t,
      'work-hours',
      WorkScheduleScreen(api: api, me: api.meData, days: api.scheduleData, onMeChanged: (_) {}),
      logical: _frame,
      statusInset: 44,
    );
  });

  testWidgets('capture availability', skip: !shotsEnabled, (t) async {
    await captureScreen(
      t,
      'availability',
      Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              key: const Key('open'),
              onPressed: () => openAvailability(context, api: _data(), available: true),
              child: const Text('open'),
            ),
          ),
        ),
      ),
      logical: _frame,
      statusInset: 44,
      settle: (t) async {
        await t.pumpAndSettle();
        await tap(t, 'open');
      },
    );
  });
}
